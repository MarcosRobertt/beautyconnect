import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/storage/whatsapp_service.dart';
import '../../../shared/widgets/status_chip.dart';
import '../../agenda/controllers/agendamento_controller.dart';
import '../../agenda/models/agendamento.dart';
import '../../clientes/controllers/cliente_controller.dart';
import '../../clientes/models/cliente.dart';
import '../../configuracoes/screens/metas_screen.dart';
import '../../configuracoes/screens/whatsapp_config_screen.dart';
import '../../financeiro/screens/despesas_screen.dart';
import '../../produtos/screens/produtos_screen.dart';
import '../controllers/dashboard_controller.dart';

String formatarMoeda(double valor) {
  return 'R\$ ${valor.toStringAsFixed(2).replaceAll('.', ',')}';
}

String formatarData(DateTime data) {
  final meses = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
  final diasSemana = ['Segunda-feira', 'Terça-feira', 'Quarta-feira', 'Quinta-feira', 'Sexta-feira', 'Sábado', 'Domingo'];
  return '${diasSemana[data.weekday - 1]}, ${data.day} de ${meses[data.month - 1]}';
}

String _formatarMesAno(DateTime data) {
  final meses = ['JANEIRO', 'FEVEREIRO', 'MARÇO', 'ABRIL', 'MAIO', 'JUNHO', 'JULHO', 'AGOSTO', 'SETEMBRO', 'OUTUBRO', 'NOVEMBRO', 'DEZEMBRO'];
  return '${meses[data.month - 1]} DE ${data.year}';
}

String _formatarDiaCurto(DateTime data) {
  final diasSemana = ['Segunda-feira', 'Terça-feira', 'Quarta-feira', 'Quinta-feira', 'Sexta-feira', 'Sábado', 'Domingo'];
  return '${diasSemana[data.weekday - 1]}, ${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}';
}

class _ClienteInativo {
  const _ClienteInativo({
    required this.cliente,
    required this.dias,
    required this.ultimaData,
  });

  final Cliente cliente;
  final int dias;
  final DateTime ultimaData;
}

class _ResumoDiaReceita {
  _ResumoDiaReceita({
    required this.data,
    required this.valor,
    required this.qtd,
  });

  final DateTime data;
  double valor;
  int qtd;
}

class _GrupoDiaComandas {
  _GrupoDiaComandas({required this.rotuloDia, required this.itens});

  final String rotuloDia;
  final List<Agendamento> itens;
}

class _GrupoMesComandas {
  _GrupoMesComandas({required this.rotuloMes, required this.dias});

  final String rotuloMes;
  final List<_GrupoDiaComandas> dias;
}

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  static const Color _primaryColor = Color(0xFF3A4E40);
  static const Color _lightAccent = Color(0xFFE8EFEA);
  static const Color _borderAccent = Color(0xFFB5C4B9);

  String _periodoSelecionado = 'Hoje';

  Widget _buildBotaoAtalho({
    required IconData icone,
    required String label,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
            color: _lightAccent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _borderAccent.withOpacity(0.6)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icone, size: 22, color: _primaryColor),
              const SizedBox(height: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _primaryColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardProximoAtendimento({
    required BuildContext context,
    required Agendamento? proximo,
    required Map<String, Cliente> clientesPorId,
  }) {
    if (proximo == null) {
      return Container(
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
            const Row(
              children: [
                Icon(Icons.schedule, color: Colors.white70, size: 15),
                SizedBox(width: 6),
                Text(
                  'PRÓXIMO ATENDIMENTO',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Agenda livre hoje',
              style: TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Nenhum atendimento pendente para o restante do dia.',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                minimumSize: const Size(0, 34),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: () => context.push(AppRoutes.agendaNovo),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Agendar cliente', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    }

    final ehBloqueio = proximo.clienteId == 'BLOQUEIO';
    final cliente = clientesPorId[proximo.clienteId];
    final nomeCliente = cliente?.nome ?? (ehBloqueio ? 'Compromisso Pessoal' : 'Cliente removido');

    return Container(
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
          const Row(
            children: [
              Icon(Icons.schedule, color: Colors.white70, size: 15),
              SizedBox(width: 6),
              Text(
                'PRÓXIMO ATENDIMENTO',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${proximo.horaInicio} • $nomeCliente',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            ehBloqueio ? proximo.servico : '${proximo.servico} • ${formatarMoeda(proximo.valor)}',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!ehBloqueio)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.white.withOpacity(0.14),
                    side: BorderSide(color: Colors.white.withOpacity(0.35)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    minimumSize: const Size(0, 34),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                  onPressed: () {
                    if (cliente != null && cliente.telefone.trim().isNotEmpty) {
                      WhatsAppService.enviarConfirmacao(
                        telefone: cliente.telefone,
                        nomeCliente: cliente.nome,
                        agendamento: proximo,
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Cliente sem telefone cadastrado.')),
                      );
                    }
                  },
                  icon: const Icon(Icons.chat_bubble_outline, size: 15),
                  label: const Text('WhatsApp', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _primaryColor,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  minimumSize: const Size(0, 34),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                onPressed: () => context.push('${AppRoutes.agenda}/editar/${proximo.id}'),
                icon: const Icon(Icons.receipt_long_outlined, size: 15),
                label: Text(
                  ehBloqueio ? 'Abrir' : 'Comanda',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(agendamentoControllerProvider);

    final metasNuvem = ref.watch(metasControllerProvider).value ?? const {};
    final hoje = DateTime.now();
    final chaveMesAtual = '${hoje.year}-${hoje.month.toString().padLeft(2, '0')}';

    final metaAtiva = metasNuvem[chaveMesAtual] ?? MetaMensal(
      faturamentoMensal: 6000,
      faturamentoDiario: 250,
      atendimentosMensal: 80,
      atendimentosDiario: 4,
    );

    final int metaAtendimentosDia = metaAtiva.atendimentosDiario > 0 ? metaAtiva.atendimentosDiario : 1;
    final double metaFaturamentoDia = metaAtiva.faturamentoDiario > 0 ? metaAtiva.faturamentoDiario : 1.0;
    final double metaFaturamentoSemana = metaFaturamentoDia * 5;
    final double metaFaturamentoMes = metaAtiva.faturamentoMensal > 0 ? metaAtiva.faturamentoMensal : (metaFaturamentoDia * 20);

    final metricas = ref.watch(dashboardMetricsProvider);
    final clientesAsync = ref.watch(clienteControllerProvider);
    final todosAgendamentosAsync = ref.watch(todosAgendamentosProvider);

    final rotuloData = formatarData(hoje);

    final clientes = clientesAsync.value ?? [];
    final Map<String, Cliente> clientesPorId = {};
    for (final c in clientes) {
      clientesPorId[c.id] = c;
    }
    final todosAgendamentos = todosAgendamentosAsync.value ?? [];

    final hojeZerado = DateTime(hoje.year, hoje.month, hoje.day);

    final aniversariantesProximos = clientes.where((c) {
      if (c.aniversario == null) return false;
      var niverEsteAno = DateTime(hoje.year, c.aniversario!.month, c.aniversario!.day);
      if (niverEsteAno.isBefore(hojeZerado)) {
        niverEsteAno = DateTime(hoje.year + 1, c.aniversario!.month, c.aniversario!.day);
      }
      final diff = niverEsteAno.difference(hojeZerado).inDays;
      return diff >= 0 && diff <= 15;
    }).toList();

    final List<_ClienteInativo> inativas = [];
    for (final c in clientes) {
      final agendamentosCliente = todosAgendamentos.where((a) =>
        a.clienteId == c.id && a.status != AgendamentoStatus.cancelado
      ).toList();

      if (agendamentosCliente.isNotEmpty) {
        agendamentosCliente.sort((a, b) => b.data.compareTo(a.data));
        final ultimoAgendamento = agendamentosCliente.first;
        final diasSemVir = hojeZerado.difference(DateTime(ultimoAgendamento.data.year, ultimoAgendamento.data.month, ultimoAgendamento.data.day)).inDays;

        if (diasSemVir > 25) {
          inativas.add(_ClienteInativo(cliente: c, dias: diasSemVir, ultimaData: ultimoAgendamento.data));
        }
      }
    }
    final totalNotificacoes = aniversariantesProximos.length + inativas.length;

    final ontemZerado = hojeZerado.subtract(const Duration(days: 1));
    final inicioSemanaAtual = hojeZerado.subtract(Duration(days: hojeZerado.weekday - 1));
    final inicioSemanaAnterior = inicioSemanaAtual.subtract(const Duration(days: 7));
    final fimSemanaAnterior = inicioSemanaAtual.subtract(const Duration(seconds: 1));
    final inicioMesAtual = DateTime(hoje.year, hoje.month, 1);
    final inicioMesAnterior = DateTime(hoje.year, hoje.month - 1, 1);
    final fimMesAnterior = DateTime(hoje.year, hoje.month, 0, 23, 59, 59);

    double fatHoje = 0, fatOntem = 0;
    double fatSemana = 0, fatSemanaAnt = 0;
    double fatMes = 0, fatMesAnt = 0;

    int qtdHoje = 0, qtdOntem = 0;
    int qtdSemana = 0, qtdSemanaAnt = 0;
    int qtdMes = 0, qtdMesAnt = 0;

    for (final a in todosAgendamentos) {
      if (a.clienteId == 'BLOQUEIO' || a.status == AgendamentoStatus.cancelado) continue;
      final d = a.data;
      final val = a.valor;

      if (d.year == hoje.year && d.month == hoje.month && d.day == hoje.day) {
        fatHoje += val;
        qtdHoje++;
      } else if (d.year == ontemZerado.year && d.month == ontemZerado.month && d.day == ontemZerado.day) {
        fatOntem += val;
        qtdOntem++;
      }

      if (!d.isBefore(inicioSemanaAtual)) {
        fatSemana += val;
        qtdSemana++;
      } else if (!d.isBefore(inicioSemanaAnterior) && !d.isAfter(fimSemanaAnterior)) {
        fatSemanaAnt += val;
        qtdSemanaAnt++;
      }

      if (!d.isBefore(inicioMesAtual)) {
        fatMes += val;
        qtdMes++;
      } else if (!d.isBefore(inicioMesAnterior) && !d.isAfter(fimMesAnterior)) {
        fatMesAnt += val;
        qtdMesAnt++;
      }
    }

    final tmHoje = qtdHoje > 0 ? fatHoje / qtdHoje : 0.0;
    final tmOntem = qtdOntem > 0 ? fatOntem / qtdOntem : 0.0;
    final tmSemana = qtdSemana > 0 ? fatSemana / qtdSemana : 0.0;
    final tmSemanaAnt = qtdSemanaAnt > 0 ? fatSemanaAnt / qtdSemanaAnt : 0.0;
    final tmMes = qtdMes > 0 ? fatMes / qtdMes : 0.0;
    final tmMesAnt = qtdMesAnt > 0 ? fatMesAnt / qtdMesAnt : 0.0;

    final valFatAtual = _periodoSelecionado == 'Hoje' ? fatHoje : (_periodoSelecionado == 'Semana' ? fatSemana : fatMes);
    final valTMAtual = _periodoSelecionado == 'Hoje' ? tmHoje : (_periodoSelecionado == 'Semana' ? tmSemana : tmMes);
    final valTMAnt = _periodoSelecionado == 'Hoje' ? tmOntem : (_periodoSelecionado == 'Semana' ? tmSemanaAnt : tmMesAnt);

    final metaAtivaFaturamento = _periodoSelecionado == 'Hoje'
        ? metaFaturamentoDia
        : (_periodoSelecionado == 'Semana' ? metaFaturamentoSemana : metaFaturamentoMes);

    final comandasPendentes = todosAgendamentos.where((a) =>
        a.clienteId != 'BLOQUEIO' &&
        a.status == AgendamentoStatus.agendado &&
        a.data.isBefore(hojeZerado)
    ).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAF9),
      appBar: AppBar(
        toolbarHeight: 56,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: const Color(0xFFF9FAF9),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 15,
              backgroundColor: _primaryColor,
              child: Icon(Icons.water_drop, color: Colors.white, size: 15),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('BeautyConnect', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1F2A22))),
                Text('by studio condeza', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w400, color: Colors.grey.shade600)),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Central de Lembretes',
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_outlined, color: _primaryColor),
                if (totalNotificacoes > 0)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                      constraints: const BoxConstraints(minWidth: 15, minHeight: 15),
                      child: Text(
                        '$totalNotificacoes',
                        style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            onPressed: () => _mostrarCentralNotificacoes(context, aniversariantesProximos, inativas),
          ),
          IconButton(
            tooltip: 'Agenda Inteligente',
            icon: const Icon(Icons.auto_graph, color: _primaryColor),
            onPressed: () => context.push(AppRoutes.agendaInteligente),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: metricas.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _primaryColor)),
        error: (e, _) => Center(child: Text('Erro: $e')),
        data: (m) {
          final totalAtendimentosReaisHoje = m.agendaHoje.where((a) => a.clienteId != 'BLOQUEIO').length;
          final pctAtendimentos = (totalAtendimentosReaisHoje / metaAtendimentosDia).clamp(0.0, 1.0);
          final pctFaturamento = (valFatAtual / metaAtivaFaturamento).clamp(0.0, 1.0);

          String subtituloTicket = _periodoSelecionado == 'Hoje'
              ? 'Média diária'
              : (_periodoSelecionado == 'Semana' ? 'Média semanal' : 'Média mensal');
          Color corSubTicket = Colors.grey.shade600;
          if (valTMAnt > 0) {
            final variacao = ((valTMAtual - valTMAnt) / valTMAnt) * 100;
            subtituloTicket = '${variacao > 0 ? '+' : ''}${variacao.toStringAsFixed(0)}% vs ant.';
            corSubTicket = variacao >= 0 ? Colors.green.shade700 : Colors.red.shade700;
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
            children: [
              // 📅 DATA + SELETOR UNIFICADO DE PERÍODO
              Row(
                children: [
                  Expanded(
                    child: Text(
                      rotuloData,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1F2A22),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: _lightAccent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _borderAccent),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isDense: true,
                        value: _periodoSelecionado,
                        icon: const Icon(Icons.keyboard_arrow_down, size: 16, color: _primaryColor),
                        style: const TextStyle(fontSize: 12, color: _primaryColor, fontWeight: FontWeight.bold),
                        items: const [
                          DropdownMenuItem(value: 'Hoje', child: Text('Hoje')),
                          DropdownMenuItem(value: 'Semana', child: Text('Semana')),
                          DropdownMenuItem(value: 'Mês', child: Text('Mês')),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _periodoSelecionado = val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // ⚡ 4 ATALHOS RÁPIDOS DE ROTINA
              Row(
                children: [
                  _buildBotaoAtalho(
                    icone: Icons.calendar_today_outlined,
                    label: '+ Agendar',
                    onTap: () => context.push(AppRoutes.agendaNovo),
                  ),
                  const SizedBox(width: 8),
                  _buildBotaoAtalho(
                    icone: Icons.shopping_bag_outlined,
                    label: 'Venda Loja',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ProdutosScreen()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildBotaoAtalho(
                    icone: Icons.receipt_long_outlined,
                    label: '+ Despesa',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const DespesasScreen()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildBotaoAtalho(
                    icone: Icons.wechat,
                    label: 'WhatsApp',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const WhatsAppConfigScreen()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 🎯 CARD HERO: PRÓXIMO ATENDIMENTO
              _buildCardProximoAtendimento(
                context: context,
                proximo: m.proximo,
                clientesPorId: clientesPorId,
              ),
              const SizedBox(height: 14),

              // 📊 TIRA COMPACTA DE 3 KPIS
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Atendimentos
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _borderAccent.withOpacity(0.7)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Atendimentos', style: TextStyle(fontSize: 11, color: Colors.grey.shade700, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      '$totalAtendimentosReaisHoje/$metaAtendimentosDia',
                                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _primaryColor),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    value: pctAtendimentos,
                                    strokeWidth: 3,
                                    backgroundColor: Colors.grey.shade200,
                                    color: pctAtendimentos >= 1.0 ? Colors.green.shade600 : _primaryColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              totalAtendimentosReaisHoje >= metaAtendimentosDia ? 'Meta batida! 🎉' : 'Meta: $metaAtendimentosDia',
                              style: TextStyle(
                                fontSize: 10,
                                color: totalAtendimentosReaisHoje >= metaAtendimentosDia ? Colors.green.shade700 : Colors.grey.shade600,
                                fontWeight: totalAtendimentosReaisHoje >= metaAtendimentosDia ? FontWeight.bold : FontWeight.normal,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // 2. Faturamento (clicável para detalhes de receita)
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _mostrarDetalhesReceita(context, todosAgendamentos),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: _borderAccent.withOpacity(0.7)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text('Faturamento', style: TextStyle(fontSize: 11, color: Colors.grey.shade700, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  ),
                                  Icon(Icons.chevron_right, size: 13, color: Colors.grey.shade500),
                                ],
                              ),
                              const SizedBox(height: 6),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  formatarMoeda(valFatAtual),
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _primaryColor),
                                ),
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: pctFaturamento,
                                  minHeight: 4,
                                  backgroundColor: Colors.grey.shade200,
                                  color: pctFaturamento >= 1.0 ? Colors.green.shade600 : _primaryColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Meta: R\$ ${metaAtivaFaturamento.toStringAsFixed(0)}',
                                style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // 3. Ticket Médio
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _borderAccent.withOpacity(0.7)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Ticket Médio', style: TextStyle(fontSize: 11, color: Colors.grey.shade700, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 8),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                formatarMoeda(valTMAtual),
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _primaryColor),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              subtituloTicket,
                              style: TextStyle(fontSize: 10, color: corSubTicket, fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // ⚠️ FAIXA FINA DE COMANDAS PENDENTES
              if (comandasPendentes.isNotEmpty) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
                      builder: (context) => const _ModalComandasPendentes(),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.orange.shade300, width: 1.2),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, color: Colors.orange.shade800, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${comandasPendentes.length} comanda(s) pendente(s)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.orange.shade900,
                              fontSize: 13,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'VER',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.orange.shade900,
                                fontSize: 12,
                              ),
                            ),
                            Icon(Icons.chevron_right, size: 18, color: Colors.orange.shade900),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 🗓️ AGENDA DE HOJE (TOTALMENTE VISÍVEL E SEM SOBREPOSIÇÃO)
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _borderAccent.withOpacity(0.7)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Agenda de hoje',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1F2A22)),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => context.go(AppRoutes.agenda),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Ver completa',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _primaryColor),
                                ),
                                Icon(Icons.chevron_right, size: 16, color: _primaryColor),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 14),
                    if (m.agendaHoje.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(
                          child: Text('Nenhum agendamento para hoje.', style: TextStyle(color: Colors.grey, fontSize: 13)),
                        ),
                      )
                    else
                      ...m.agendaHoje.map((a) {
                        final ehBloqueio = a.clienteId == 'BLOQUEIO';
                        final nomeCliente = clientesPorId[a.clienteId]?.nome ?? (ehBloqueio ? 'Compromisso Pessoal' : 'Cliente removido');
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                            decoration: BoxDecoration(
                              color: _lightAccent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              a.horaInicio,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: _primaryColor),
                            ),
                          ),
                          title: Text(
                            nomeCliente,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            ehBloqueio ? a.servico : '${a.servico} • ${formatarMoeda(a.valor)}',
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: StatusChip(status: a.status),
                          onTap: () => context.push('${AppRoutes.agenda}/editar/${a.id}'),
                        );
                      }),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _mostrarCentralNotificacoes(BuildContext context, List<Cliente> aniversariantes, List<_ClienteInativo> inativas) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) => _ModalCentralNotificacoes(aniversariantes: aniversariantes, inativas: inativas),
    );
  }

  void _mostrarDetalhesReceita(BuildContext context, List<Agendamento> agendamentos) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) => _ModalDetalhesReceita(agendamentos: agendamentos),
    );
  }
}

class _ModalCentralNotificacoes extends StatelessWidget {
  const _ModalCentralNotificacoes({required this.aniversariantes, required this.inativas});
  final List<Cliente> aniversariantes;
  final List<_ClienteInativo> inativas;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: SafeArea(
        child: Container(
          height: MediaQuery.of(context).size.height * 0.75,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Central de Lembretes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))]),
              const SizedBox(height: 12),
              TabBar(
                labelColor: Theme.of(context).colorScheme.primary,
                unselectedLabelColor: Colors.grey,
                indicatorColor: Theme.of(context).colorScheme.primary,
                tabs: [
                  Tab(text: 'Aniversários (${aniversariantes.length})'),
                  Tab(text: 'Inativas (${inativas.length})'),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: TabBarView(
                  children: [
                    aniversariantes.isEmpty
                        ? const Center(child: Text('Nenhum aniversário nos próximos 15 dias.'))
                        : ListView.separated(
                            itemCount: aniversariantes.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final cliente = aniversariantes[index];
                              final dia = cliente.aniversario?.day.toString().padLeft(2, '0');
                              final mes = cliente.aniversario?.month.toString().padLeft(2, '0');
                              return ListTile(
                                leading: const CircleAvatar(backgroundColor: Colors.purple, child: Icon(Icons.cake, color: Colors.white, size: 20)),
                                title: Text(cliente.nome, style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text('Aniversário em: $dia/$mes'),
                                trailing: IconButton(
                                  icon: const Icon(Icons.chat, color: Colors.green),
                                  tooltip: 'Enviar Parabéns no WhatsApp',
                                  onPressed: () {
                                    final agendamentoNiver = Agendamento(
                                      id: 'niver',
                                      clienteId: cliente.id,
                                      data: DateTime.now(),
                                      horaInicio: '🎉',
                                      horaFim: '🎂',
                                      duracaoMinutos: 0,
                                      servico: 'Especial Aniversário',
                                      valor: 0.0,
                                      status: AgendamentoStatus.agendado,
                                      observacao: 'Feliz Aniversário!',
                                      createdAt: DateTime.now(),
                                      updatedAt: DateTime.now(),
                                    );
                                    WhatsAppService.enviarConfirmacao(telefone: cliente.telefone, nomeCliente: cliente.nome, agendamento: agendamentoNiver);
                                  },
                                ),
                              );
                            },
                          ),
                    inativas.isEmpty
                        ? const Center(child: Text('Nenhuma cliente inativa encontrada.'))
                        : ListView.separated(
                            itemCount: inativas.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final item = inativas[index];
                              final cliente = item.cliente;
                              final dias = item.dias;
                              return ListTile(
                                leading: CircleAvatar(backgroundColor: Colors.orange.shade100, child: Icon(Icons.warning_amber_rounded, color: Colors.orange.shade800, size: 20)),
                                title: Text(cliente.nome, style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text('Sem agendar há $dias dias'),
                                trailing: IconButton(
                                  icon: const Icon(Icons.chat, color: Colors.green),
                                  tooltip: 'Convidar no WhatsApp',
                                  onPressed: () {
                                    final agendamentoRetorno = Agendamento(
                                      id: 'retorno',
                                      clienteId: cliente.id,
                                      data: DateTime.now(),
                                      horaInicio: '💅',
                                      horaFim: '✨',
                                      duracaoMinutos: 0,
                                      servico: 'Retorno / Manutenção',
                                      valor: 0.0,
                                      status: AgendamentoStatus.agendado,
                                      observacao: 'Sentimos sua falta!',
                                      createdAt: DateTime.now(),
                                      updatedAt: DateTime.now(),
                                    );
                                    WhatsAppService.enviarConfirmacao(telefone: cliente.telefone, nomeCliente: cliente.nome, agendamento: agendamentoRetorno);
                                  },
                                ),
                              );
                            },
                          ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModalDetalhesReceita extends StatefulWidget {
  const _ModalDetalhesReceita({required this.agendamentos});
  final List<Agendamento> agendamentos;

  @override
  State<_ModalDetalhesReceita> createState() => _ModalDetalhesReceitaState();
}

class _ModalDetalhesReceitaState extends State<_ModalDetalhesReceita> {
  String _opcaoFiltro = 'Este Mês';

  @override
  Widget build(BuildContext context) {
    final hoje = DateTime.now();
    DateTime inicio;
    DateTime fim;
    if (_opcaoFiltro == 'Hoje') {
      inicio = DateTime(hoje.year, hoje.month, hoje.day);
      fim = DateTime(hoje.year, hoje.month, hoje.day, 23, 59, 59);
    } else if (_opcaoFiltro == 'Esta Semana') {
      final inicioSemana = hoje.subtract(Duration(days: hoje.weekday % 7));
      inicio = DateTime(inicioSemana.year, inicioSemana.month, inicioSemana.day);
      fim = inicio.add(const Duration(days: 7));
    } else if (_opcaoFiltro == 'Mês Anterior') {
      inicio = DateTime(hoje.year, hoje.month - 1, 1);
      fim = DateTime(hoje.year, hoje.month, 0, 23, 59, 59);
    } else {
      inicio = DateTime(hoje.year, hoje.month, 1);
      fim = DateTime(hoje.year, hoje.month + 1, 0, 23, 59, 59);
    }

    final filtrados = widget.agendamentos.where((a) =>
      a.clienteId != 'BLOQUEIO' &&
      a.status != AgendamentoStatus.cancelado &&
      a.data.isAfter(inicio.subtract(const Duration(seconds: 1))) &&
      a.data.isBefore(fim.add(const Duration(seconds: 1)))
    ).toList();

    double totalConfirmado = 0.0;
    double totalPendente = 0.0;
    final Map<FormaPagamento, double> totalPorForma = {};
    for (final f in FormaPagamento.values) {
      totalPorForma[f] = 0.0;
    }

    for (final a in filtrados) {
      if (a.status == AgendamentoStatus.concluido || a.status == AgendamentoStatus.confirmado) {
        totalConfirmado += a.valor;
      } else if (a.status == AgendamentoStatus.agendado) {
        totalPendente += a.valor;
      }
      final forma = a.formaPagamento ?? FormaPagamento.pendente;
      totalPorForma[forma] = (totalPorForma[forma] ?? 0.0) + a.valor;
    }

    final Map<String, _ResumoDiaReceita> agrupaPorDia = {};
    for (final a in filtrados) {
      final chaveDia = '${a.data.year}-${a.data.month.toString().padLeft(2, '0')}-${a.data.day.toString().padLeft(2, '0')}';
      if (!agrupaPorDia.containsKey(chaveDia)) {
        agrupaPorDia[chaveDia] = _ResumoDiaReceita(data: a.data, valor: 0.0, qtd: 0);
      }
      agrupaPorDia[chaveDia]!.valor += a.valor;
      agrupaPorDia[chaveDia]!.qtd += 1;
    }

    final listaDias = agrupaPorDia.values.toList();
    listaDias.sort((a, b) => b.data.compareTo(a.data));

    return SafeArea(
      child: Container(
        height: MediaQuery.of(context).size.height * 0.8,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Análise de Receita', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))]),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'Hoje', label: Text('Hoje', style: TextStyle(fontSize: 11))),
                  ButtonSegment(value: 'Esta Semana', label: Text('Semana', style: TextStyle(fontSize: 11))),
                  ButtonSegment(value: 'Este Mês', label: Text('Este Mês', style: TextStyle(fontSize: 11))),
                  ButtonSegment(value: 'Mês Anterior', label: Text('Mês Ant.', style: TextStyle(fontSize: 11))),
                ],
                selected: {_opcaoFiltro},
                onSelectionChanged: (set) => setState(() => _opcaoFiltro = set.first),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.green.shade200)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Realizado / Confirmado', style: TextStyle(fontSize: 11, color: Colors.green, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(formatarMoeda(totalConfirmado), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.green)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.blue.shade200)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Previsto (Aguardando)', style: TextStyle(fontSize: 11, color: Colors.blue, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(formatarMoeda(totalPendente), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Formas de Pagamento', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: FormaPagamento.values.map((forma) {
                  final valorForma = totalPorForma[forma] ?? 0.0;
                  if (valorForma == 0.0) return const SizedBox.shrink();
                  return Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.grey.shade300)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(forma.rotulo, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                        const SizedBox(width: 6),
                        Text(formatarMoeda(valorForma), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.purple)),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Detalhamento por Dia', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 8),
            Expanded(
              child: listaDias.isEmpty
                  ? const Center(child: Text('Nenhum faturamento registrado para este período.'))
                  : ListView.separated(
                      itemCount: listaDias.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final item = listaDias[i];
                        final dataItem = item.data;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${dataItem.day.toString().padLeft(2, '0')}/${dataItem.month.toString().padLeft(2, '0')}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          subtitle: Text('${item.qtd} atendimento(s)', style: const TextStyle(fontSize: 12)),
                          trailing: Text(formatarMoeda(item.valor), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.purple)),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// 🎯 Encaminha a utilizadora para a Comanda (Centralização DRY)
class _ModalComandasPendentes extends ConsumerWidget {
  const _ModalComandasPendentes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todosAgendamentosAsync = ref.watch(todosAgendamentosProvider);
    final clientesAsync = ref.watch(clienteControllerProvider);

    final clientes = clientesAsync.value ?? [];
    final Map<String, String> clientesPorId = {};
    for (final c in clientes) {
      clientesPorId[c.id] = c.nome;
    }

    final hoje = DateTime.now();
    final hojeZerado = DateTime(hoje.year, hoje.month, hoje.day);

    final pendentes = (todosAgendamentosAsync.value ?? []).where((a) =>
        a.clienteId != 'BLOQUEIO' &&
        a.status == AgendamentoStatus.agendado &&
        a.data.isBefore(hojeZerado)
    ).toList();

    pendentes.sort((a, b) {
      final cmp = a.data.compareTo(b.data);
      if (cmp == 0) return a.horaInicio.compareTo(b.horaInicio);
      return cmp;
    });

    final List<_GrupoMesComandas> gruposMes = [];
    for (final a in pendentes) {
      final mesStr = _formatarMesAno(a.data);
      final diaStr = _formatarDiaCurto(a.data);

      _GrupoMesComandas? grupoMes;
      for (final g in gruposMes) {
        if (g.rotuloMes == mesStr) {
          grupoMes = g;
          break;
        }
      }
      if (grupoMes == null) {
        grupoMes = _GrupoMesComandas(rotuloMes: mesStr, dias: []);
        gruposMes.add(grupoMes);
      }

      _GrupoDiaComandas? grupoDia;
      for (final d in grupoMes.dias) {
        if (d.rotuloDia == diaStr) {
          grupoDia = d;
          break;
        }
      }
      if (grupoDia == null) {
        grupoDia = _GrupoDiaComandas(rotuloDia: diaStr, itens: []);
        grupoMes.dias.add(grupoDia);
      }
      grupoDia.itens.add(a);
    }

    return SafeArea(
      child: Container(
        height: MediaQuery.of(context).size.height * 0.8,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Resolva suas Pendências', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ],
            ),
            const SizedBox(height: 8),
            const Text('Acesse a comanda para realizar o fechamento.', style: TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 16),
            Expanded(
              child: pendentes.isEmpty
                  ? const Center(child: Text('Tudo certo! Nenhuma comanda pendente.', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)))
                  : ListView(
                      children: gruposMes.map((mesEntry) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 16, bottom: 8),
                              child: Text('🗓️ ${mesEntry.rotuloMes}', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey.shade800, fontSize: 12)),
                            ),
                            ...mesEntry.dias.map((diaEntry) {
                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: Colors.grey.shade300)),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: const BorderRadius.vertical(top: Radius.circular(8))),
                                      child: Text('📅 ${diaEntry.rotuloDia}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    ),
                                    ...diaEntry.itens.map((a) {
                                      final nomeCliente = clientesPorId[a.clienteId] ?? 'Cliente não encontrado';
                                      return ListTile(
                                        title: Text('${a.horaInicio} · $nomeCliente', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                        subtitle: Text(a.servico, style: const TextStyle(fontSize: 12)),
                                        trailing: FilledButton(
                                          style: FilledButton.styleFrom(backgroundColor: Colors.purple, padding: const EdgeInsets.symmetric(horizontal: 12)),
                                          onPressed: () {
                                            Navigator.pop(context);
                                            context.push('${AppRoutes.agenda}/editar/${a.id}');
                                          },
                                          child: const Text('ABRIR COMANDA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              );
                            }),
                          ],
                        );
                      }).toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
