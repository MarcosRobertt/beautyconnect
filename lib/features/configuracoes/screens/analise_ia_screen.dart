import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/storage/whatsapp_service.dart';
import '../../agenda/controllers/agendamento_controller.dart';
import '../../agenda/models/agendamento.dart';
import '../../agenda/services/inteligencia_service.dart';
import '../../clientes/controllers/cliente_controller.dart';
import '../../clientes/models/cliente.dart';
import 'metas_screen.dart';

String formatarMoedaIA(double valor) => 'R\$ ${valor.toStringAsFixed(2).replaceAll('.', ',')}';

class _PrevisaoIA {
  const _PrevisaoIA({
    required this.realizado,
    required this.agendadoFuturo,
    required this.previsaoIA,
    required this.tendencia,
  });

  final double realizado;
  final double agendadoFuturo;
  final double previsaoIA;
  final String tendencia;
}

class _ClienteAtrasadoIA {
  const _ClienteAtrasadoIA({
    required this.id,
    required this.nome,
    required this.telefone,
    required this.sugerida,
  });

  final String id;
  final String nome;
  final String telefone;
  final DateTime sugerida;
}

class AnaliseIaScreen extends ConsumerStatefulWidget {
  const AnaliseIaScreen({super.key});

  @override
  ConsumerState<AnaliseIaScreen> createState() => _AnaliseIaScreenState();
}

class _AnaliseIaScreenState extends ConsumerState<AnaliseIaScreen> {
  DateTime _mesSelecionado = DateTime(DateTime.now().year, DateTime.now().month, 1);
  int? _diaSelecionadoCalor;
  final NumberFormat _fmtMoeda = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final NumberFormat _fmtMoedaCurta = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$', decimalDigits: 0);

  // 🎨 IDENTIDADE VISUAL (VERDE SÁLVIA)
  static const Color _primaryColor = Color(0xFF3A4E40);
  static const Color _lightAccent = Color(0xFFE8EFEA);
  static const Color _borderAccent = Color(0xFFB5C4B9);

  // ============================================================================
  // 🧠 ALGORITMO PREDITIVO DE FATURAMENTO (PRECISO E CONDICIONAL)
  // ============================================================================
  _PrevisaoIA _processarInteligenciaArtificial(List<Agendamento> todosAgendamentos, DateTime mesAlvo) {
    final hoje = DateTime.now();
    final hojeZerado = DateTime(hoje.year, hoje.month, hoje.day);
    final mesAtualInicio = DateTime(hoje.year, hoje.month, 1);
    final ehMesAtual = mesAlvo.year == hoje.year && mesAlvo.month == hoje.month;
    final ehMesFuturo = mesAlvo.isAfter(mesAtualInicio);
    final diasNoMes = DateUtils.getDaysInMonth(mesAlvo.year, mesAlvo.month);

    final int diaAtual = ehMesAtual ? hoje.day : diasNoMes;
    final int diasRestantes = ehMesAtual ? (diasNoMes - diaAtual) : 0;

    double realizado = 0.0;
    double agendadoFuturo = 0.0;

    for (final a in todosAgendamentos) {
      if (a.status == AgendamentoStatus.cancelado || a.clienteId == 'BLOQUEIO') continue;
      if (a.data.year != mesAlvo.year || a.data.month != mesAlvo.month) continue;

      if (ehMesFuturo) {
        agendadoFuturo += a.valor;
      } else if (!ehMesAtual) {
        realizado += a.valor;
      } else {
        if (a.data.isBefore(hojeZerado) || (a.data.day == hoje.day && a.status == AgendamentoStatus.concluido)) {
          realizado += a.valor;
        } else {
          agendadoFuturo += a.valor;
        }
      }
    }

    final baseGarantida = realizado + agendadoFuturo;

    if (ehMesFuturo) {
      return _PrevisaoIA(
        realizado: 0.0,
        agendadoFuturo: agendadoFuturo,
        previsaoIA: agendadoFuturo,
        tendencia: agendadoFuturo > 0
            ? 'Agenda futura em formação para este mês'
            : 'Nenhum agendamento futuro registrado ainda',
      );
    }

    if (!ehMesAtual || diasRestantes <= 0) {
      return _PrevisaoIA(
        realizado: realizado,
        agendadoFuturo: 0.0,
        previsaoIA: realizado,
        tendencia: realizado > 0 ? 'Mês fechado consolidado' : 'Sem movimentação registrada no mês',
      );
    }

    if (baseGarantida <= 0) {
      return const _PrevisaoIA(
        realizado: 0.0,
        agendadoFuturo: 0.0,
        previsaoIA: 0.0,
        tendencia: 'Sem movimentação registrada neste mês ainda',
      );
    }

    final mediaDiariaRealizada = realizado / (diaAtual <= 0 ? 1 : diaAtual);
    final projecaoMatematica = realizado + (mediaDiariaRealizada * diasRestantes);

    double previsaoIA = baseGarantida;
    String tendencia = 'Consolidada (agenda futura sustentando o fechamento)';

    if (projecaoMatematica > baseGarantida && realizado > 0) {
      previsaoIA = (projecaoMatematica * 0.6) + (baseGarantida * 0.4);
      tendencia = 'Em alta (ritmo diário acima da agenda futura)';
    }

    return _PrevisaoIA(
      realizado: realizado,
      agendadoFuturo: agendadoFuturo,
      previsaoIA: previsaoIA,
      tendencia: tendencia,
    );
  }

  String _gerarDicaEstrategica({
    required double realizado,
    required double agendado,
    required double previsao,
    required double metaMes,
    required int diaAtual,
    required bool ehMesAtual,
    required bool ehMesFuturo,
  }) {
    if (realizado <= 0 && agendado <= 0) {
      return 'Nenhum atendimento registrado neste mês ainda. Assim que os agendamentos entrarem na agenda, a IA calcula seu ritmo real e sugere ações personalizadas.';
    }
    if (ehMesFuturo) {
      return 'Você já tem ${_fmtMoeda.format(agendado)} garantidos na agenda futura deste mês. Antecipe convites de manutenção para fechar os horários estratégicos.';
    }
    if (!ehMesAtual) {
      if (realizado >= metaMes && metaMes > 0) {
        return 'Mês encerrado acima da meta (${_fmtMoedaCurta.format(metaMes)})! Use o Mapa de Calor para identificar os dias de maior procura e repetir a estratégia.';
      }
      return 'Mês consolidado em ${_fmtMoeda.format(realizado)}. Toque nos dias do Mapa de Calor abaixo para revisar picos e lacunas de faturamento.';
    }
    if (metaMes > 0 && previsao >= metaMes) {
      return 'Ritmo excelente: a projeção atual já supera sua meta mensal de ${_fmtMoedaCurta.format(metaMes)}. Foco em pontualidade e adicionais na cadeira para elevar o ticket médio.';
    }
    if (diaAtual < 12 && agendado < realizado) {
      return 'Início de mês com agenda futura leve. Acione clientes da aba Retenção para preencher as próximas duas semanas com antecedência.';
    }
    if (diaAtual >= 20 && agendado > (realizado * 0.4)) {
      return 'Reta final aquecida! Sua agenda futura está forte. Priorize confirmações no WhatsApp para zerar faltas e garantir o fechamento previsto.';
    }
    final faltaMeta = metaMes > previsao ? (metaMes - previsao) : 0.0;
    if (faltaMeta > 0) {
      return 'Faltam ${_fmtMoedaCurta.format(faltaMeta)} na projeção para bater a meta do mês. Divulgue os horários livres do seu dia mais ocioso para acelerar o fechamento.';
    }
    return 'Ritmo financeiro estável considerando o histórico realizado e a agenda futura confirmada.';
  }

  void _abrirModalTreinarIA(BuildContext context, WidgetRef ref, Cliente cliente) {
    final profController = TextEditingController(text: cliente.profissao ?? '');
    final obsController = TextEditingController(text: cliente.observacoes);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (modalCtx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
            left: 20,
            right: 20,
            top: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.psychology, color: _primaryColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Treinar IA — ${cliente.nome}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _primaryColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.pop(modalCtx),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Adicione informações para a IA gerar dicas de vendas no próximo atendimento.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: profController,
                decoration: InputDecoration(
                  labelText: 'Qual a profissão dela?',
                  hintText: 'Ex: Enfermeira, Advogada, Estudante',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: obsController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Observações Estratégicas',
                  hintText: 'Ex: Vai viajar mês que vem, prefere unha curta, etc.',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _primaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  final atualizado = cliente.copyWith(
                    profissao: profController.text.trim(),
                    observacoes: obsController.text.trim(),
                  );
                  ref.read(clienteControllerProvider.notifier).salvar(atualizado);
                  Navigator.pop(modalCtx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('IA alimentada com sucesso!'), backgroundColor: _primaryColor),
                  );
                },
                icon: const Icon(Icons.check),
                label: const Text('Salvar e Treinar IA', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      },
    ).whenComplete(() {
      profController.dispose();
      obsController.dispose();
    });
  }

  void _abrirListaTreinarIA(BuildContext context, WidgetRef ref, List<Cliente> pendentes) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (modalCtx) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(modalCtx).size.height * 0.75,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                  child: Row(
                    children: [
                      const Icon(Icons.model_training, color: _primaryColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Treine sua IA (${pendentes.length})',
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: _primaryColor),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(modalCtx),
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Complete profissão ou observações para enriquecer as sugestões da IA:',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
                const SizedBox(height: 10),
                const Divider(height: 1),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: pendentes.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (ctx, i) {
                      final c = pendentes[i];
                      final faltaProf = c.profissao == null || c.profissao!.trim().isEmpty;
                      final faltaObs = c.observacoes.trim().isEmpty;
                      final detalheFalta = (faltaProf && faltaObs)
                          ? 'Falta: Profissão e Observações'
                          : (faltaProf ? 'Falta: Profissão' : 'Falta: Observações');

                      return Card(
                        elevation: 0,
                        margin: EdgeInsets.zero,
                        color: const Color(0xFFF9FAF9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: _borderAccent),
                        ),
                        child: ListTile(
                          dense: true,
                          title: Text(c.nome, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          subtitle: Text(detalheFalta, style: TextStyle(fontSize: 11.5, color: Colors.orange.shade800)),
                          trailing: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _primaryColor,
                              side: const BorderSide(color: _primaryColor),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            onPressed: () {
                              Navigator.pop(modalCtx);
                              _abrirModalTreinarIA(context, ref, c);
                            },
                            child: const Text('Preencher', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _nomeDiaSemanaCompleto(int weekday) {
    const mapa = {
      1: 'Segunda',
      2: 'Terça',
      3: 'Quarta',
      4: 'Quinta',
      5: 'Sexta',
      6: 'Sábado',
      7: 'Domingo',
    };
    return mapa[weekday] ?? 'Terça';
  }

  String _rotuloMesCurto(DateTime data) {
    final s = DateFormat('MMM yyyy', 'pt_BR').format(data).replaceAll('.', '');
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  String _rotuloMesAnteriorCurto(DateTime mesAtual) {
    final ant = DateTime(mesAtual.year, mesAtual.month - 1, 1);
    return DateFormat('MMM', 'pt_BR').format(ant).replaceAll('.', '').toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final clientesAsync = ref.watch(clienteControllerProvider);
    final todosAgendamentosAsync = ref.watch(todosAgendamentosProvider);
    final metasNuvem = ref.watch(metasControllerProvider).value ?? const {};
    final fmtData = DateFormat('dd/MM/yyyy');
    final hoje = DateTime.now();

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAF9),
      appBar: AppBar(
        toolbarHeight: 54,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: const Color(0xFFF9FAF9),
        title: const Text(
          'Relatório Gerencial (IA)',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: _primaryColor),
        ),
        actions: [
          todosAgendamentosAsync.maybeWhen(
            data: (todos) {
              DateTime dataMaisAntiga = DateTime(hoje.year, 1, 1);
              for (final a in todos) {
                if (a.clienteId == 'BLOQUEIO' || a.status == AgendamentoStatus.cancelado) continue;
                final m = DateTime(a.data.year, a.data.month, 1);
                if (m.isBefore(dataMaisAntiga)) dataMaisAntiga = m;
              }

              final List<DateTime> listaCompletaMeses = [];
              DateTime mesCursor = DateTime(hoje.year, hoje.month < 12 ? 12 : hoje.month, 1);
              while (!mesCursor.isBefore(dataMaisAntiga)) {
                listaCompletaMeses.add(mesCursor);
                mesCursor = DateTime(mesCursor.year, mesCursor.month - 1, 1);
              }
              if (!listaCompletaMeses.any((m) => m.year == _mesSelecionado.year && m.month == _mesSelecionado.month)) {
                listaCompletaMeses.insert(0, _mesSelecionado);
              }

              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: _lightAccent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _borderAccent),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<DateTime>(
                        isDense: true,
                        value: _mesSelecionado,
                        icon: const Icon(Icons.keyboard_arrow_down, size: 17, color: _primaryColor),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _primaryColor),
                        items: listaCompletaMeses.map((data) {
                          return DropdownMenuItem(
                            value: data,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.calendar_month, size: 14, color: _primaryColor),
                                const SizedBox(width: 5),
                                Text(_rotuloMesCurto(data)),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              _mesSelecionado = v;
                              _diaSelecionadoCalor = null;
                            });
                          }
                        },
                      ),
                    ),
                  ),
                ),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: clientesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _primaryColor)),
        error: (e, _) => Center(child: Text('Erro: $e')),
        data: (clientes) {
          return todosAgendamentosAsync.when(
            loading: () => const Center(child: CircularProgressIndicator(color: _primaryColor)),
            error: (e, _) => Center(child: Text('Erro: $e')),
            data: (todos) {
              final inicioMes = _mesSelecionado;
              final fimMes = DateTime(_mesSelecionado.year, _mesSelecionado.month + 1, 0, 23, 59, 59);
              final inicioMesAnterior = DateTime(_mesSelecionado.year, _mesSelecionado.month - 1, 1);
              final fimMesAnterior = DateTime(_mesSelecionado.year, _mesSelecionado.month, 0, 23, 59, 59);

              final mesAtualInicio = DateTime(hoje.year, hoje.month, 1);
              final ehMesAtual = _mesSelecionado.year == hoje.year && _mesSelecionado.month == hoje.month;
              final ehMesFuturo = _mesSelecionado.isAfter(mesAtualInicio);

              // Meta Mensal ativa do mês selecionado (sem leituras extras)
              final chaveMes = '${_mesSelecionado.year}-${_mesSelecionado.month.toString().padLeft(2, '0')}';
              final metaAtiva = metasNuvem[chaveMes] ?? MetaMensal(
                faturamentoMensal: 6000,
                faturamentoDiario: 250,
                atendimentosMensal: 80,
                atendimentosDiario: 4,
              );
              final double metaMensalValor = metaAtiva.faturamentoMensal > 0 ? metaAtiva.faturamentoMensal : 6000.0;

              // Processamento da IA Preditiva
              final dadosIA = _processarInteligenciaArtificial(todos, _mesSelecionado);

              double receitaMes = 0, receitaMesAnterior = 0;
              int procedimentosMes = 0, procedimentosMesAnterior = 0;
              int minutosMes = 0, minutosMesAnterior = 0;

              final Map<String, double> servicosMes = {};
              final Map<String, double> servicosMesAnterior = {};
              final Map<int, double> faturamentoPorDia = {};
              final Map<int, int> atendimentosPorDia = {};
              final Map<int, double> faturamentoPorDiaAnterior = {};
              final Map<int, double> receitaPorDiaSemana = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0};

              final Set<String> clientesAtendidosMes = {};
              final Set<String> clientesAtendidosMesAnterior = {};
              final Map<String, DateTime> primeiraVisitaCliente = {};

              for (final a in todos) {
                if (a.clienteId == 'BLOQUEIO' || a.status == AgendamentoStatus.cancelado) continue;
                if (!primeiraVisitaCliente.containsKey(a.clienteId) || a.data.isBefore(primeiraVisitaCliente[a.clienteId]!)) {
                  primeiraVisitaCliente[a.clienteId] = a.data;
                }
              }

              for (final a in todos) {
                if (a.clienteId == 'BLOQUEIO' || a.status == AgendamentoStatus.cancelado) continue;

                if (!a.data.isBefore(inicioMes) && !a.data.isAfter(fimMes)) {
                  receitaMes += a.valor;
                  procedimentosMes++;
                  minutosMes += a.duracaoMinutos;
                  servicosMes[a.servico] = (servicosMes[a.servico] ?? 0) + a.valor;
                  faturamentoPorDia[a.data.day] = (faturamentoPorDia[a.data.day] ?? 0) + a.valor;
                  atendimentosPorDia[a.data.day] = (atendimentosPorDia[a.data.day] ?? 0) + 1;
                  clientesAtendidosMes.add(a.clienteId);

                  receitaPorDiaSemana[a.data.weekday] = (receitaPorDiaSemana[a.data.weekday] ?? 0) + a.valor;
                } else if (!a.data.isBefore(inicioMesAnterior) && !a.data.isAfter(fimMesAnterior)) {
                  receitaMesAnterior += a.valor;
                  procedimentosMesAnterior++;
                  minutosMesAnterior += a.duracaoMinutos;
                  servicosMesAnterior[a.servico] = (servicosMesAnterior[a.servico] ?? 0) + a.valor;
                  faturamentoPorDiaAnterior[a.data.day] = (faturamentoPorDiaAnterior[a.data.day] ?? 0) + a.valor;
                  clientesAtendidosMesAnterior.add(a.clienteId);
                }
              }

              int clientesNovasMes = 0;
              for (final cid in clientesAtendidosMes) {
                final pv = primeiraVisitaCliente[cid];
                if (pv != null && !pv.isBefore(inicioMes) && !pv.isAfter(fimMes)) {
                  clientesNovasMes++;
                }
              }

              final diasTrabalhadosMes = faturamentoPorDia.keys.length;
              final diasTrabalhadosMesAnterior = faturamentoPorDiaAnterior.keys.length;

              final tmMes = procedimentosMes > 0 ? receitaMes / procedimentosMes : 0.0;
              final tmMesAnterior = procedimentosMesAnterior > 0 ? receitaMesAnterior / procedimentosMesAnterior : 0.0;
              final horasMes = minutosMes / 60.0;
              final horasMesAnterior = minutosMesAnterior / 60.0;
              final rentabilidadeHora = horasMes > 0 ? receitaMes / horasMes : 0.0;
              final rentabilidadeHoraAnterior = horasMesAnterior > 0 ? receitaMesAnterior / horasMesAnterior : 0.0;

              String servicoDestaque = '';
              double valorCrescimentoServico = 0;
              servicosMes.forEach((nome, valorAtual) {
                final diff = valorAtual - (servicosMesAnterior[nome] ?? 0.0);
                if (diff > valorCrescimentoServico) {
                  valorCrescimentoServico = diff;
                  servicoDestaque = nome;
                }
              });

              // Ritmo real por dia da semana (somente quando há dados no mês)
              int melhorDiaSemana = 6;
              double maiorReceitaDiaSemana = -1;
              int diaMaisLivre = 2;
              double menorReceitaDiaSemana = double.infinity;

              if (procedimentosMes > 0) {
                for (final dia in [1, 2, 3, 4, 5, 6, 7]) {
                  final rec = receitaPorDiaSemana[dia] ?? 0.0;
                  if (rec > maiorReceitaDiaSemana) {
                    maiorReceitaDiaSemana = rec;
                    melhorDiaSemana = dia;
                  }
                }
                // Para "Mais livre", avalia dias úteis típicos de salão (Ter a Sáb)
                for (final dia in [2, 3, 4, 5, 6]) {
                  final rec = receitaPorDiaSemana[dia] ?? 0.0;
                  if (rec < menorReceitaDiaSemana) {
                    menorReceitaDiaSemana = rec;
                    diaMaisLivre = dia;
                  }
                }
              }
              final nomeMelhorDia = _nomeDiaSemanaCompleto(melhorDiaSemana);
              final nomeDiaFraco = _nomeDiaSemanaCompleto(diaMaisLivre);

              // Alvos estratégicos (mantido 100% intacto com InteligenciaService)
              final List<_ClienteAtrasadoIA> atrasados = [];
              for (final c in clientes) {
                final doCliente = todos.where((a) => a.clienteId == c.id).toList();
                final info = InteligenciaService.calcularParaCliente(doCliente);
                if (info.atrasado && info.proximaDataSugerida != null) {
                  atrasados.add(_ClienteAtrasadoIA(
                    id: c.id,
                    nome: c.nome,
                    telefone: c.telefone,
                    sugerida: info.proximaDataSugerida!,
                  ));
                }
              }
              atrasados.sort((a, b) => a.sugerida.compareTo(b.sugerida));

              // Base "Treine sua IA" completa + progresso
              final clientesParaTreinarTodos = clientes.where((c) {
                final semProfissao = c.profissao == null || c.profissao!.trim().isEmpty;
                final semObs = c.observacoes.trim().isEmpty;
                return semProfissao || semObs;
              }).toList();
              final int totalClientesBase = clientes.length;
              final int treinadasCount = totalClientesBase - clientesParaTreinarTodos.length;
              final double pctTreinadas = totalClientesBase > 0 ? (treinadasCount / totalClientesBase).clamp(0.0, 1.0) : 1.0;

              // Variação do Hero Card vs mês anterior
              final double valorPrincipalHero = ehMesAtual ? dadosIA.previsaoIA : receitaMes;
              final String rotuloMesAnt = _rotuloMesAnteriorCurto(_mesSelecionado);
              String badgeVariacaoHero = 'Sem base vs $rotuloMesAnt';
              Color corBadgeHeroBg = Colors.white.withOpacity(0.14);
              Color corBadgeHeroTxt = Colors.white70;
              if (receitaMesAnterior > 0 && valorPrincipalHero > 0) {
                final varPct = ((valorPrincipalHero - receitaMesAnterior) / receitaMesAnterior) * 100;
                badgeVariacaoHero = '${varPct >= 0 ? '+' : ''}${varPct.toStringAsFixed(0)}% vs $rotuloMesAnt';
                corBadgeHeroBg = varPct >= 0 ? Colors.green.shade400.withOpacity(0.25) : Colors.red.shade300.withOpacity(0.25);
                corBadgeHeroTxt = varPct >= 0 ? const Color(0xFFC8F7D6) : const Color(0xFFFFD1D1);
              } else if (valorPrincipalHero > 0 && receitaMesAnterior <= 0) {
                badgeVariacaoHero = 'Novo ritmo';
                corBadgeHeroBg = Colors.green.shade400.withOpacity(0.25);
                corBadgeHeroTxt = const Color(0xFFC8F7D6);
              }

              final double pctMetaHero = metaMensalValor > 0 ? (valorPrincipalHero / metaMensalValor).clamp(0.0, 1.0) : 0.0;

              // Texto preciso de comparação da hora/cadeira para o Sócio Estratégico
              String comparativoHoraTexto;
              if (rentabilidadeHoraAnterior <= 0) {
                comparativoHoraTexto = 'sem base no mês anterior';
              } else if ((rentabilidadeHora - rentabilidadeHoraAnterior).abs() < 0.5) {
                comparativoHoraTexto = 'estável vs mês passado';
              } else if (rentabilidadeHora > rentabilidadeHoraAnterior) {
                final p = ((rentabilidadeHora - rentabilidadeHoraAnterior) / rentabilidadeHoraAnterior) * 100;
                comparativoHoraTexto = '+${p.toStringAsFixed(0)}% vs mês passado';
              } else {
                final p = ((rentabilidadeHoraAnterior - rentabilidadeHora) / rentabilidadeHoraAnterior) * 100;
                comparativoHoraTexto = '-${p.toStringAsFixed(0)}% vs mês passado';
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                children: [
                  // =========================================================
                  // 💚 HERO CARD FINANCEIRO & PREVISÃO (OPÇÃO 2)
                  // =========================================================
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _primaryColor,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: _primaryColor.withOpacity(0.18),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.auto_awesome, color: Color(0xFFC8E2CF), size: 15),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      ehMesAtual
                                          ? 'PREVISÃO DE FECHAMENTO (IA)'
                                          : (ehMesFuturo ? 'AGENDA PREVISTA NO MÊS' : 'FATURAMENTO CONSOLIDADO'),
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.5,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: corBadgeHeroBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                badgeVariacaoHero,
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: corBadgeHeroTxt),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _fmtMoeda.format(valorPrincipalHero),
                            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          dadosIA.tendencia,
                          style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: pctMetaHero,
                            minHeight: 5,
                            backgroundColor: Colors.white.withOpacity(0.18),
                            color: pctMetaHero >= 1.0 ? Colors.greenAccent.shade200 : const Color(0xFFC5D8CB),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Realizado ${_fmtMoedaCurta.format(dadosIA.realizado)}',
                                style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                'Futuro ${_fmtMoedaCurta.format(dadosIA.agendadoFuturo)}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                'Meta ${_fmtMoedaCurta.format(metaMensalValor)}',
                                textAlign: TextAlign.end,
                                style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // =========================================================
                  // 📊 TIRA 1 DE 3 KPIS PRINCIPAIS (SEM CORTE HORIZONTAL)
                  // =========================================================
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _CardKpiCompactoIA(
                            titulo: 'Ticket Médio',
                            valor: tmMes > 0 ? _fmtMoedaCurta.format(tmMes) : 'R\$ 0',
                            subtitulo: 'por serviço',
                            valorAtual: tmMes,
                            valorAnterior: tmMesAnterior,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CardKpiCompactoIA(
                            titulo: 'Hora Cadeira',
                            valor: rentabilidadeHora > 0 ? '${_fmtMoedaCurta.format(rentabilidadeHora)}/h' : 'R\$ 0/h',
                            subtitulo: 'produtividade',
                            valorAtual: rentabilidadeHora,
                            valorAnterior: rentabilidadeHoraAnterior,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CardKpiCompactoIA(
                            titulo: 'Atendimentos',
                            valor: '$procedimentosMes',
                            subtitulo: 'no período',
                            valorAtual: procedimentosMes.toDouble(),
                            valorAnterior: procedimentosMesAnterior.toDouble(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // 📊 TIRA 2 DE 3 KPIS DE PRODUTIVIDADE (SEM CORTE HORIZONTAL)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _CardKpiCompactoIA(
                            titulo: 'Clientes',
                            valor: '${clientesAtendidosMes.length}',
                            subtitulo: clientesNovasMes > 0 ? '$clientesNovasMes nova(s) ✨' : 'atendidas',
                            valorAtual: clientesAtendidosMes.length.toDouble(),
                            valorAnterior: clientesAtendidosMesAnterior.length.toDouble(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CardKpiCompactoIA(
                            titulo: 'Horas Trab.',
                            valor: '${horasMes.toStringAsFixed(1)}h',
                            subtitulo: 'em cadeira',
                            valorAtual: horasMes,
                            valorAnterior: horasMesAnterior,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CardKpiCompactoIA(
                            titulo: 'Dias Trab.',
                            valor: '$diasTrabalhadosMes',
                            subtitulo: 'com receita',
                            valorAtual: diasTrabalhadosMes.toDouble(),
                            valorAnterior: diasTrabalhadosMesAnterior.toDouble(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // =========================================================
                  // 🗓️ MAPA DE CALOR MENSAL INTERATIVO (CENTRO DA OPÇÃO 2)
                  // =========================================================
                  _CalendarioMensalCalorInterativo(
                    mesReferencia: _mesSelecionado,
                    faturamentoPorDia: faturamentoPorDia,
                    atendimentosPorDia: atendimentosPorDia,
                    diaSelecionado: _diaSelecionadoCalor,
                    onSelecionarDia: (dia) => setState(() => _diaSelecionadoCalor = dia),
                  ),
                  const SizedBox(height: 12),

                  // =========================================================
                  // 📈 RITMO POR DIA DA SEMANA (COM BASE REAL)
                  // =========================================================
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _borderAccent),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Ritmo por Dia da Semana',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1F2A22)),
                        ),
                        const SizedBox(height: 10),
                        if (procedimentosMes == 0)
                          Text(
                            'Sem atendimentos registrados neste mês para comparar os dias da semana.',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                          )
                        else
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.green.shade200),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('★ Melhor dia', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.green.shade800)),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$nomeMelhorDia (${_fmtMoedaCurta.format(maiorReceitaDiaSemana)})',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.green.shade900),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.shade50,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.amber.shade200),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('🕒 Mais livre', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.orange.shade800)),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$nomeDiaFraco (${_fmtMoedaCurta.format(menorReceitaDiaSemana)})',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.orange.shade900),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 💡 DICA IA CONDICIONAL
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber.shade200),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.lightbulb_outline, color: Colors.amber.shade900, size: 19),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _gerarDicaEstrategica(
                              realizado: dadosIA.realizado,
                              agendado: dadosIA.agendadoFuturo,
                              previsao: dadosIA.previsaoIA,
                              metaMes: metaMensalValor,
                              diaAtual: hoje.day,
                              ehMesAtual: ehMesAtual,
                              ehMesFuturo: ehMesFuturo,
                            ),
                            style: TextStyle(color: Colors.amber.shade900, fontSize: 12, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // =========================================================
                  // 🧠 DIAGNÓSTICO DE NEGÓCIOS (SÓCIO ESTRATÉGICO)
                  // =========================================================
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _borderAccent),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.psychology, color: _primaryColor, size: 24),
                            SizedBox(width: 8),
                            Text('Sócio Estratégico (IA)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: _primaryColor)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (procedimentosMes == 0)
                          Text(
                            'Ainda não há atendimentos registrados em ${_rotuloMesCurto(_mesSelecionado)} para gerar o diagnóstico de eficiência e marketing. Selecione um mês com movimento no topo ou registre novos agendamentos.',
                            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700, height: 1.4),
                          )
                        else ...[
                          _BlocoTextoIA(
                            titulo: 'Eficiência de Tempo:',
                            texto: 'Você trabalhou ${horasMes.toStringAsFixed(1)} horas neste mês em $diasTrabalhadosMes dia(s). '
                                'Sua hora na cadeira rendeu ${formatarMoedaIA(rentabilidadeHora)} ($comparativoHoraTexto).',
                          ),
                          if (servicoDestaque.isNotEmpty && valorCrescimentoServico > 0) ...[
                            const SizedBox(height: 10),
                            _BlocoTextoIA(
                              titulo: 'Mix de Serviços:',
                              texto: 'O serviço "$servicoDestaque" puxou o crescimento do mês trazendo ${formatarMoedaIA(valorCrescimentoServico)} a mais que no mês anterior.',
                            ),
                          ],
                          const SizedBox(height: 10),
                          _BlocoTextoIA(
                            titulo: 'Plano de Ação (Marketing):',
                            texto: '$nomeDiaFraco é o dia com mais espaço livre na semana (${_fmtMoedaCurta.format(menorReceitaDiaSemana)}). '
                                'Evite dar desconto no preço principal — crie um mimo de valor agregado (ex.: "Combo $nomeDiaFraco VIP" com hidratação inclusa).',
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // =========================================================
                  // 🎯 TREINE SUA IA (COMPACTO COM PROGRESSO + MODAL COMPLETO)
                  // =========================================================
                  if (clientesParaTreinarTodos.isNotEmpty) ...[
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _abrirListaTreinarIA(context, ref, clientesParaTreinarTodos),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _borderAccent),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.model_training, color: _primaryColor, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Treine sua IA • ${(pctTreinadas * 100).round()}% completo',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: _primaryColor),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  '${clientesParaTreinarTodos.length} pend.',
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.orange.shade800),
                                ),
                                const Icon(Icons.chevron_right, size: 18, color: _primaryColor),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: pctTreinadas,
                                minHeight: 5,
                                backgroundColor: _lightAccent,
                                color: _primaryColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Toque para completar profissão e observações das clientes.',
                              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // =========================================================
                  // 🔄 ALVOS ESTRATÉGICOS (REATIVAÇÃO — PRESERVADO INTACTO)
                  // =========================================================
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Alvos Estratégicos (Reativação)',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1F2A22)),
                      ),
                      if (atrasados.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: Colors.orange.shade100, borderRadius: BorderRadius.circular(10)),
                          child: Text('${atrasados.length}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.orange.shade900)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Clientes com ciclo de retorno atrasado segundo o histórico individual:',
                    style: TextStyle(fontSize: 11.5, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  if (atrasados.isEmpty)
                    Card(
                      elevation: 0,
                      color: Colors.white,
                      shape: RoundedRectangleBorder(side: const BorderSide(color: _borderAccent), borderRadius: BorderRadius.circular(12)),
                      child: const Padding(
                        padding: EdgeInsets.all(14),
                        child: Text('Sua taxa de retenção está excelente! Nenhuma cliente fora do ciclo.', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                    )
                  else
                    ...atrasados.map((c) => Card(
                          elevation: 0,
                          color: Colors.white,
                          shape: RoundedRectangleBorder(side: BorderSide(color: Colors.orange.shade200), borderRadius: BorderRadius.circular(12)),
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            dense: true,
                            leading: CircleAvatar(
                              backgroundColor: Colors.orange.shade50,
                              child: Icon(Icons.auto_graph, color: Colors.orange.shade800, size: 19),
                            ),
                            title: Text(c.nome, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            subtitle: Text('Ciclo atrasado desde ${fmtData.format(c.sugerida)}', style: const TextStyle(fontSize: 11.5)),
                            trailing: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _primaryColor,
                                side: const BorderSide(color: _primaryColor),
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                              ),
                              icon: const Icon(Icons.wechat, size: 16),
                              label: const Text('Abordar', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                              onPressed: () {
                                final agendamentoOferta = Agendamento(
                                  id: 'oferta_ia',
                                  clienteId: c.id,
                                  data: DateTime.now(),
                                  horaInicio: '✨',
                                  horaFim: '🎁',
                                  duracaoMinutos: 0,
                                  servico: 'Condição VIP ($nomeDiaFraco)',
                                  valor: 0.0,
                                  status: AgendamentoStatus.agendado,
                                  observacao: 'Oferta Estratégica.',
                                  createdAt: DateTime.now(),
                                  updatedAt: DateTime.now(),
                                );
                                WhatsAppService.enviarConfirmacao(
                                  telefone: c.telefone,
                                  nomeCliente: c.nome,
                                  agendamento: agendamentoOferta,
                                );
                              },
                            ),
                          ),
                        )),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _CardKpiCompactoIA extends StatelessWidget {
  const _CardKpiCompactoIA({
    required this.titulo,
    required this.valor,
    required this.subtitulo,
    required this.valorAtual,
    required this.valorAnterior,
  });

  final String titulo;
  final String valor;
  final String subtitulo;
  final double valorAtual;
  final double valorAnterior;

  @override
  Widget build(BuildContext context) {
    Color corBadge = Colors.grey.shade600;
    String txtEvolucao = subtitulo;

    if (valorAnterior > 0 && valorAtual > 0) {
      final variacao = ((valorAtual - valorAnterior) / valorAnterior) * 100;
      txtEvolucao = '${variacao >= 0 ? '+' : ''}${variacao.toStringAsFixed(0)}% vs ant.';
      corBadge = variacao >= 0 ? Colors.green.shade700 : Colors.red.shade700;
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFB5C4B9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            titulo,
            style: TextStyle(fontSize: 10.5, color: Colors.grey.shade700, fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              valor,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF1F2A22)),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            txtEvolucao,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: corBadge),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _CalendarioMensalCalorInterativo extends StatelessWidget {
  const _CalendarioMensalCalorInterativo({
    required this.mesReferencia,
    required this.faturamentoPorDia,
    required this.atendimentosPorDia,
    required this.diaSelecionado,
    required this.onSelecionarDia,
  });

  final DateTime mesReferencia;
  final Map<int, double> faturamentoPorDia;
  final Map<int, int> atendimentosPorDia;
  final int? diaSelecionado;
  final ValueChanged<int> onSelecionarDia;

  static const Color _primaryColor = Color(0xFF3A4E40);
  static const Color _lightAccent = Color(0xFFE8EFEA);
  static const Color _borderAccent = Color(0xFFB5C4B9);

  String _diaSemanaCurto(DateTime d) {
    const mapa = {1: 'Seg', 2: 'Ter', 3: 'Qua', 4: 'Qui', 5: 'Sex', 6: 'Sáb', 7: 'Dom'};
    return mapa[d.weekday] ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final diasNoMes = DateTime(mesReferencia.year, mesReferencia.month + 1, 0).day;
    final primeiroDiaDaSemana = DateTime(mesReferencia.year, mesReferencia.month, 1).weekday;

    double maiorDiaValor = 0.0;
    int? diaPico;
    faturamentoPorDia.forEach((dia, valor) {
      if (valor > maiorDiaValor) {
        maiorDiaValor = valor;
        diaPico = dia;
      }
    });

    final int? diaAtivo = diaSelecionado ?? diaPico;

    final List<Widget> diasGrid = [];
    for (final d in ['D', 'S', 'T', 'Q', 'Q', 'S', 'S']) {
      diasGrid.add(Center(child: Text(d, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.grey.shade600))));
    }

    final ajusteSemana = primeiroDiaDaSemana == 7 ? 0 : primeiroDiaDaSemana;
    for (int i = 0; i < ajusteSemana; i++) {
      diasGrid.add(const SizedBox());
    }

    for (int dia = 1; dia <= diasNoMes; dia++) {
      final faturamento = faturamentoPorDia[dia] ?? 0.0;
      final selecionado = diaAtivo == dia;
      Color corFundo = const Color(0xFFF6F8F6);
      Color corTexto = Colors.grey.shade700;

      if (faturamento > 0 && maiorDiaValor > 0) {
        final ratio = faturamento / maiorDiaValor;
        if (ratio >= 0.8) {
          corFundo = _primaryColor;
          corTexto = Colors.white;
        } else if (ratio >= 0.5) {
          corFundo = const Color(0xFF6B8573);
          corTexto = Colors.white;
        } else if (ratio >= 0.25) {
          corFundo = const Color(0xFFA7BCAE);
          corTexto = const Color(0xFF1F2A22);
        } else {
          corFundo = const Color(0xFFD6E2DA);
          corTexto = const Color(0xFF1F2A22);
        }
      }

      diasGrid.add(
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => onSelecionarDia(dia),
          child: Container(
            margin: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              color: corFundo,
              borderRadius: BorderRadius.circular(8),
              border: selecionado
                  ? Border.all(color: _primaryColor, width: 2.2)
                  : (faturamento == 0 ? Border.all(color: Colors.grey.shade200) : null),
            ),
            child: Center(
              child: Text(
                '$dia',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selecionado || faturamento > 0 ? FontWeight.bold : FontWeight.w500,
                  color: corTexto,
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Barra de detalhe do dia selecionado
    String textoDetalheDia = 'Toque em um dia para consultar detalhes • Sem faturamento no mês';
    if (diaAtivo != null) {
      final dataDia = DateTime(mesReferencia.year, mesReferencia.month, diaAtivo);
      final fatDia = faturamentoPorDia[diaAtivo] ?? 0.0;
      final qtdDia = atendimentosPorDia[diaAtivo] ?? 0;
      final ehPico = diaPico != null && diaAtivo == diaPico && fatDia > 0;
      final prefixo = ehPico ? '🏆 ' : '📅 ';
      final sufixo = ehPico ? ' • Pico do mês' : '';
      textoDetalheDia = qtdDia > 0
          ? '${prefixo}Dia ${diaAtivo.toString().padLeft(2, '0')} (${_diaSemanaCurto(dataDia)}) • ${formatarMoedaIA(fatDia)} • $qtdDia ${qtdDia == 1 ? 'atend.' : 'atends.'}$sufixo'
          : '📅 Dia ${diaAtivo.toString().padLeft(2, '0')} (${_diaSemanaCurto(dataDia)}) • Sem atendimentos registrados';
    }

    Widget quadradinhoLegenda(Color cor) {
      return Container(
        width: 10,
        height: 10,
        margin: const EdgeInsets.symmetric(horizontal: 1.5),
        decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(2.5)),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderAccent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(
                child: Text(
                  'Mapa de Calor Mensal',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: Color(0xFF1F2A22)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Baixo', style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                  const SizedBox(width: 4),
                  quadradinhoLegenda(const Color(0xFFD6E2DA)),
                  quadradinhoLegenda(const Color(0xFFA7BCAE)),
                  quadradinhoLegenda(const Color(0xFF6B8573)),
                  quadradinhoLegenda(_primaryColor),
                  const SizedBox(width: 4),
                  Text('Pico', style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.15,
            children: diasGrid,
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: _lightAccent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _borderAccent.withOpacity(0.7)),
            ),
            child: Text(
              textoDetalheDia,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _primaryColor),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _BlocoTextoIA extends StatelessWidget {
  const _BlocoTextoIA({required this.titulo, required this.texto});
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(color: Colors.black87, fontSize: 12.5, height: 1.4),
        children: [
          TextSpan(text: '$titulo ', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1F2A22))),
          TextSpan(text: texto),
        ],
      ),
    );
  }
}
