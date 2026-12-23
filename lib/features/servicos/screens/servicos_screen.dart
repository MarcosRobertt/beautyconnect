import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../../agenda/controllers/agendamento_controller.dart';
import '../../agenda/models/agendamento.dart';
import '../../clientes/controllers/cliente_controller.dart';
import '../../clientes/models/cliente.dart';
import '../../configuracoes/screens/metas_screen.dart';
import '../controllers/servico_controller.dart';
import '../models/servico.dart';

@JS('window.open')
external void _abrirUrlWeb(String url, String target);

class ServicosScreen extends ConsumerStatefulWidget {
  const ServicosScreen({super.key});

  @override
  ConsumerState<ServicosScreen> createState() => _ServicosScreenState();
}

class _ServicosScreenState extends ConsumerState<ServicosScreen> {
  // 🎨 IDENTIDADE VISUAL (VERDE SÁLVIA)
  static const Color _primaryColor = Color(0xFF3A4E40);
  static const Color _lightAccent = Color(0xFFE8EFEA);
  static const Color _borderAccent = Color(0xFFB5C4B9);

  final TextEditingController _buscaController = TextEditingController();
  String _filtroDuracao = 'TODOS';
  String _ordenacao = 'NOME';

  @override
  void dispose() {
    _buscaController.dispose();
    super.dispose();
  }

  String _formatarDuracao(int minutos) {
    if (minutos <= 0) return '0 min';
    final horas = minutos ~/ 60;
    final resto = minutos % 60;
    if (horas > 0 && resto > 0) return '${horas}h ${resto}m';
    if (horas > 0) return '${horas}h';
    return '$minutos min';
  }

  double _valorPorHora(Servico s) {
    if (s.duracaoMin <= 0) return 0.0;
    return (s.valor / s.duracaoMin) * 60.0;
  }

  int _contarFiltrosAtivos() {
    int total = 0;
    if (_filtroDuracao != 'TODOS') total++;
    if (_ordenacao != 'NOME') total++;
    return total;
  }

  String _rotuloDuracaoFiltro() {
    if (_filtroDuracao == 'ATE_60') return 'Até 60 min';
    if (_filtroDuracao == 'ACIMA_60') return 'Mais de 60 min';
    return 'Todas';
  }

  String _rotuloOrdenacao() {
    if (_ordenacao == 'MAIOR_HORA') return 'Maior R\$/h';
    if (_ordenacao == 'MAIOR_VALOR') return 'Maior preço';
    if (_ordenacao == 'MENOR_TEMPO') return 'Menor tempo';
    return 'Nome (A-Z)';
  }

  Widget _buildChipFiltroAtivo(String label, VoidCallback onRemove) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _lightAccent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderAccent),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _primaryColor),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: onRemove,
            child: const Icon(Icons.close, size: 15, color: _primaryColor),
          ),
        ],
      ),
    );
  }

  void _abrirModalFiltros() {
    String tempDuracao = _filtroDuracao;
    String tempOrdenacao = _ordenacao;

    final opcoesDuracao = [
      {'id': 'TODOS', 'label': 'Todas'},
      {'id': 'ATE_60', 'label': 'Até 60 min'},
      {'id': 'ACIMA_60', 'label': 'Mais de 60 min'},
    ];

    final opcoesOrdenacao = [
      {'id': 'NOME', 'label': 'Nome (A-Z)'},
      {'id': 'MAIOR_HORA', 'label': 'Maior R\$/h'},
      {'id': 'MAIOR_VALOR', 'label': 'Maior preço'},
      {'id': 'MENOR_TEMPO', 'label': 'Menor duração'},
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 12,
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Filtrar Serviços',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _primaryColor),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.black54),
                          onPressed: () => Navigator.pop(modalContext),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    const Text('Ordenar por', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: opcoesOrdenacao.map((op) {
                        final id = op['id']!;
                        final label = op['label']!;
                        final isSelected = tempOrdenacao == id;
                        return ChoiceChip(
                          label: Text(
                            label,
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.black87,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              fontSize: 12,
                            ),
                          ),
                          selected: isSelected,
                          showCheckmark: false,
                          selectedColor: _primaryColor,
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(color: isSelected ? _primaryColor : _borderAccent),
                          ),
                          onSelected: (selected) {
                            if (selected) setModalState(() => tempOrdenacao = id);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),

                    const Text('Duração', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: opcoesDuracao.map((op) {
                        final id = op['id']!;
                        final label = op['label']!;
                        final isSelected = tempDuracao == id;
                        return ChoiceChip(
                          label: Text(
                            label,
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.black87,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              fontSize: 12,
                            ),
                          ),
                          selected: isSelected,
                          showCheckmark: false,
                          selectedColor: _primaryColor,
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(color: isSelected ? _primaryColor : _borderAccent),
                          ),
                          onSelected: (selected) {
                            if (selected) setModalState(() => tempDuracao = id);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _primaryColor,
                              side: const BorderSide(color: _primaryColor),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                            ),
                            onPressed: () {
                              setModalState(() {
                                tempDuracao = 'TODOS';
                                tempOrdenacao = 'NOME';
                              });
                              setState(() {
                                _filtroDuracao = 'TODOS';
                                _ordenacao = 'NOME';
                              });
                            },
                            child: const Text('Limpar', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: _primaryColor,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                            ),
                            onPressed: () {
                              setState(() {
                                _filtroDuracao = tempDuracao;
                                _ordenacao = tempOrdenacao;
                              });
                              Navigator.pop(modalContext);
                            },
                            child: const Text('Aplicar Filtros', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _abrirModalAgendarEnviar(Servico s, NumberFormat moeda, List<Cliente> clientes) {
    final duracaoFmt = _formatarDuracao(s.duracaoMin);
    final mensagemController = TextEditingController(
      text: 'Olá! ✨ O procedimento ${s.nome} ($duracaoFmt) está ${moeda.format(s.valor)}. Qual dia e horário prefere para agendarmos? 💅',
    );
    Cliente? clienteSelecionado;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            void enviarWhatsApp() {
              final texto = mensagemController.text.trim();
              if (texto.isEmpty) return;

              String url = 'https://wa.me/?text=${Uri.encodeComponent(texto)}';
              if (clienteSelecionado != null && clienteSelecionado!.telefone.trim().isNotEmpty) {
                var digitos = clienteSelecionado!.telefone.replaceAll(RegExp(r'[^0-9]'), '');
                if (digitos.isNotEmpty) {
                  if (digitos.length <= 11 && !digitos.startsWith('55')) {
                    digitos = '55$digitos';
                  }
                  url = 'https://wa.me/$digitos?text=${Uri.encodeComponent(texto)}';
                }
              }

              try {
                _abrirUrlWeb(url, '_blank');
              } catch (_) {
                Clipboard.setData(ClipboardData(text: texto));
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Mensagem copiada! Cole no WhatsApp da cliente.')),
                  );
                }
              }
            }

            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 12,
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Agendar & Enviar',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _primaryColor),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.black54),
                          onPressed: () => Navigator.pop(modalContext),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Resumo do procedimento
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: _lightAccent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _borderAccent),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(backgroundColor: Color(s.corValor), radius: 7),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${s.nome} • $duracaoFmt • ${moeda.format(s.valor)}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: _primaryColor,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Seletor opcional de cliente cadastrada
                    if (clientes.isNotEmpty) ...[
                      Autocomplete<Cliente>(
                        displayStringForOption: (c) => c.nome,
                        optionsBuilder: (TextEditingValue textEditingValue) {
                          final q = textEditingValue.text.trim().toLowerCase();
                          if (q.isEmpty) return const Iterable<Cliente>.empty();
                          return clientes.where((c) => c.nome.toLowerCase().contains(q));
                        },
                        onSelected: (Cliente selection) {
                          setModalState(() => clienteSelecionado = selection);
                        },
                        fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                          return TextField(
                            controller: controller,
                            focusNode: focusNode,
                            onChanged: (val) {
                              if (clienteSelecionado != null && val != clienteSelecionado!.nome) {
                                setModalState(() => clienteSelecionado = null);
                              }
                            },
                            decoration: InputDecoration(
                              labelText: 'Cliente (opcional)',
                              hintText: 'Deixe vazio para escolher no WhatsApp...',
                              prefixIcon: const Icon(Icons.person_search_outlined, size: 20, color: _primaryColor),
                              suffixIcon: clienteSelecionado != null
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 18),
                                      onPressed: () {
                                        controller.clear();
                                        setModalState(() => clienteSelecionado = null);
                                      },
                                    )
                                  : null,
                              isDense: true,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: _borderAccent),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: _primaryColor, width: 1.5),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Label + botão copiar mensagem
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Mensagem pronta para a cliente',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey.shade700),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: mensagemController.text.trim()));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Mensagem copiada! 📋'),
                                duration: Duration(seconds: 2),
                                backgroundColor: _primaryColor,
                              ),
                            );
                          },
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.copy_rounded, size: 14, color: _primaryColor),
                                SizedBox(width: 4),
                                Text('Copiar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _primaryColor)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Campo editável da mensagem
                    TextField(
                      controller: mensagemController,
                      maxLines: 4,
                      minLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      style: const TextStyle(fontSize: 13.5, height: 1.35),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xFFF9FAF9),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _borderAccent),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _primaryColor, width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.all(12),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Ações: Abrir Agenda / Enviar WhatsApp
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _primaryColor,
                              side: const BorderSide(color: _primaryColor),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () {
                              Navigator.pop(modalContext);
                              context.push(AppRoutes.agendaNovo);
                            },
                            icon: const Icon(Icons.calendar_today_outlined, size: 16),
                            label: const Text('Abrir Agenda', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: enviarWhatsApp,
                            icon: const Icon(Icons.wechat, size: 18),
                            label: const Text('Enviar WhatsApp', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      mensagemController.dispose();
    });
  }

  Future<void> _confirmarExclusao(BuildContext context, WidgetRef ref, String id) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir serviço'),
        content: const Text(
          'Tem certeza? Agendamentos que já usaram este serviço não são afetados '
          '(o nome e valor ficam gravados no histórico), mas ele deixará de aparecer '
          'para novos agendamentos.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmar == true) {
      await ref.read(servicoControllerProvider.notifier).excluir(id);
    }
  }

  void _mostrarReajusteLote(BuildContext context, WidgetRef ref, List<Servico> servicos) {
    if (servicos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nenhum serviço para reajustar.')),
      );
      return;
    }
    showDialog(
      context: context,
      builder: (context) => _ModalReajusteLote(servicos: servicos, ref: ref),
    );
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(servicoControllerProvider);
    final todosAgendamentos = ref.watch(todosAgendamentosProvider).value ?? [];
    final clientes = ref.watch(clienteControllerProvider).value ?? [];
    final metasNuvem = ref.watch(metasControllerProvider).value ?? const {};
    final moeda = NumberFormat.simpleCurrency(locale: 'pt_BR');

    // 📊 CÁLCULO DOS PROCEDIMENTOS DA SEMANA E META SEMANAL
    final hoje = DateTime.now();
    final hojeZerado = DateTime(hoje.year, hoje.month, hoje.day);
    final inicioSemanaAtual = hojeZerado.subtract(Duration(days: hojeZerado.weekday - 1));
    final fimSemanaAtual = inicioSemanaAtual.add(const Duration(days: 7)).subtract(const Duration(milliseconds: 1));

    double totalProcedimentosSemana = 0.0;
    for (final a in todosAgendamentos) {
      if (a.clienteId == 'BLOQUEIO' || a.status == AgendamentoStatus.cancelado) continue;
      if (!a.data.isBefore(inicioSemanaAtual) && !a.data.isAfter(fimSemanaAtual)) {
        totalProcedimentosSemana += a.valor;
      }
    }

    final chaveMesAtual = '${hoje.year}-${hoje.month.toString().padLeft(2, '0')}';
    final metaAtiva = metasNuvem[chaveMesAtual] ?? MetaMensal(
      faturamentoMensal: 6000,
      faturamentoDiario: 250,
      atendimentosMensal: 80,
      atendimentosDiario: 4,
    );
    final double metaFaturamentoDia = metaAtiva.faturamentoDiario > 0 ? metaAtiva.faturamentoDiario : 250.0;
    final double metaSemana = metaFaturamentoDia * 5;
    final double faltaParaMetaSemana = (metaSemana - totalProcedimentosSemana) > 0
        ? (metaSemana - totalProcedimentosSemana)
        : 0.0;
    final double progressoSemana = metaSemana > 0
        ? (totalProcedimentosSemana / metaSemana).clamp(0.0, 1.0)
        : 0.0;

    final filtrosAtivos = _contarFiltrosAtivos();
    final textoBusca = _buscaController.text.trim().toLowerCase();

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAF9),
      appBar: AppBar(
        toolbarHeight: 54,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: const Color(0xFFF9FAF9),
        titleSpacing: 16,
        title: const Text(
          'Serviços',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: _primaryColor),
        ),
        actions: [
          estado.maybeWhen(
            data: (lista) => IconButton(
              icon: const Icon(Icons.price_change_outlined, color: _primaryColor),
              tooltip: 'Reajuste em lote',
              onPressed: () => _mostrarReajusteLote(context, ref, lista),
            ),
            orElse: () => const SizedBox.shrink(),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12, left: 4),
            child: Center(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                  minimumSize: const Size(0, 36),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => context.push(AppRoutes.servicoNovo),
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Novo', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
              ),
            ),
          ),
        ],
      ),
      body: estado.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _primaryColor)),
        error: (e, _) => Center(child: Text('Erro ao carregar serviços: $e')),
        data: (lista) {
          // Melhor R$/h para destaque sutil
          double maiorValorHora = 0.0;
          double somaValorHora = 0.0;
          int countComHora = 0;
          for (final item in lista) {
            final vh = _valorPorHora(item);
            if (vh > maiorValorHora) maiorValorHora = vh;
            if (vh > 0) {
              somaValorHora += vh;
              countComHora++;
            }
          }
          final mediaValorHora = countComHora > 0 ? somaValorHora / countComHora : 0.0;

          final filtrados = lista.where((s) {
            final matchNome = textoBusca.isEmpty || s.nome.toLowerCase().contains(textoBusca);
            bool matchDuracao = true;
            if (_filtroDuracao == 'ATE_60') {
              matchDuracao = s.duracaoMin <= 60;
            } else if (_filtroDuracao == 'ACIMA_60') {
              matchDuracao = s.duracaoMin > 60;
            }
            return matchNome && matchDuracao;
          }).toList();

          if (_ordenacao == 'MAIOR_HORA') {
            filtrados.sort((a, b) => _valorPorHora(b).compareTo(_valorPorHora(a)));
          } else if (_ordenacao == 'MAIOR_VALOR') {
            filtrados.sort((a, b) => b.valor.compareTo(a.valor));
          } else if (_ordenacao == 'MENOR_TEMPO') {
            filtrados.sort((a, b) => a.duracaoMin.compareTo(b.duracaoMin));
          } else {
            filtrados.sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
          }

          return Column(
            children: [
              // 📊 CARDS DO TOPO: SERVIÇOS + PROCEDIMENTOS NA SEMANA (META)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Card Serviços
                      Expanded(
                        flex: 4,
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: _borderAccent),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Icon(Icons.local_offer_outlined, size: 18, color: _primaryColor),
                              const SizedBox(height: 8),
                              Text('Serviços', style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '${lista.length} ${lista.length == 1 ? 'ativo' : 'ativos'}',
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1F2A22)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Card Procedimentos na Semana + Meta Semanal
                      Expanded(
                        flex: 8,
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _primaryColor,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: _primaryColor.withOpacity(0.16),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Procedimentos na Semana',
                                style: TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  moeda.format(totalProcedimentosSemana),
                                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: Colors.white),
                                ),
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: progressoSemana,
                                  minHeight: 6,
                                  backgroundColor: Colors.white.withOpacity(0.2),
                                  color: faltaParaMetaSemana <= 0 ? Colors.greenAccent.shade200 : const Color(0xFFC5D8CB),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                faltaParaMetaSemana <= 0
                                    ? 'Meta semanal batida! 🎉 (${moeda.format(metaSemana)})'
                                    : 'Faltam ${moeda.format(faltaParaMetaSemana)} para a meta (${moeda.format(metaSemana)})',
                                style: const TextStyle(fontSize: 10.5, color: Colors.white70, fontWeight: FontWeight.w500),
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
              ),

              // 🔍 BUSCA + BOTÃO DE FILTROS COMPACTO
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _buscaController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Pesquisar serviço...',
                          prefixIcon: const Icon(Icons.search, color: _primaryColor),
                          suffixIcon: textoBusca.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18, color: Colors.grey),
                                  onPressed: () {
                                    _buscaController.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _borderAccent),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _borderAccent),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _primaryColor, width: 1.5),
                          ),
                          contentPadding: const EdgeInsets.symmetric(vertical: 0),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _abrirModalFiltros,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.tune, size: 18),
                            const SizedBox(width: 6),
                            const Text('Filtros', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                            if (filtrosAtivos > 0) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.22),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$filtrosAtivos',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 🏷️ CHIPS DE FILTROS ATIVOS
              if (filtrosAtivos > 0)
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      if (_ordenacao != 'NOME')
                        _buildChipFiltroAtivo(_rotuloOrdenacao(), () {
                          setState(() => _ordenacao = 'NOME');
                        }),
                      if (_filtroDuracao != 'TODOS')
                        _buildChipFiltroAtivo(_rotuloDuracaoFiltro(), () {
                          setState(() => _filtroDuracao = 'TODOS');
                        }),
                    ],
                  ),
                ),

              // 📋 LISTA DE SERVIÇOS
              Expanded(
                child: lista.isEmpty
                    ? const Center(child: Text('Nenhum serviço cadastrado ainda.', style: TextStyle(color: Colors.grey)))
                    : filtrados.isEmpty
                        ? const Center(child: Text('Nenhum serviço encontrado para este filtro.', style: TextStyle(color: Colors.grey)))
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                            itemCount: filtrados.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, i) {
                              final s = filtrados[i];
                              final valorHora = _valorPorHora(s);
                              final ehMelhorHora = maiorValorHora > 0 && (valorHora - maiorValorHora).abs() < 0.01;
                              final abaixoMedia = mediaValorHora > 0 && valorHora < (mediaValorHora * 0.85);

                              final Color bgHora = ehMelhorHora
                                  ? Colors.green.shade100
                                  : (abaixoMedia ? Colors.amber.shade100 : _lightAccent);
                              final Color txtHora = ehMelhorHora
                                  ? Colors.green.shade900
                                  : (abaixoMedia ? Colors.orange.shade900 : _primaryColor);

                              return Card(
                                margin: EdgeInsets.zero,
                                elevation: 0,
                                color: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: const BorderSide(color: _borderAccent),
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () => context.push('${AppRoutes.servicoEditar}/${s.id}'),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
                                    child: Row(
                                      children: [
                                        CircleAvatar(backgroundColor: Color(s.corValor), radius: 11),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                s.nome,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15,
                                                  color: Color(0xFF1F2A22),
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 5),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                crossAxisAlignment: WrapCrossAlignment.center,
                                                children: [
                                                  Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(Icons.schedule, size: 13, color: Colors.grey.shade600),
                                                      const SizedBox(width: 3),
                                                      Text(
                                                        _formatarDuracao(s.duracaoMin),
                                                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                                      ),
                                                    ],
                                                  ),
                                                  if (valorHora > 0)
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: bgHora,
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(
                                                        ehMelhorHora
                                                            ? 'R\$ ${valorHora.toStringAsFixed(0)}/h ★'
                                                            : 'R\$ ${valorHora.toStringAsFixed(0)}/h',
                                                        style: TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight: FontWeight.bold,
                                                          color: txtHora,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              moeda.format(s.valor),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 15,
                                                color: _primaryColor,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                InkWell(
                                                  borderRadius: BorderRadius.circular(8),
                                                  onTap: () => _abrirModalAgendarEnviar(s, moeda, clientes),
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: _lightAccent,
                                                      borderRadius: BorderRadius.circular(8),
                                                      border: Border.all(color: _borderAccent),
                                                    ),
                                                    child: const Text(
                                                      'Agendar',
                                                      style: TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight: FontWeight.bold,
                                                        color: _primaryColor,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                PopupMenuButton<String>(
                                                  padding: EdgeInsets.zero,
                                                  constraints: const BoxConstraints(minWidth: 130),
                                                  icon: Icon(Icons.more_vert, size: 20, color: Colors.grey.shade600),
                                                  onSelected: (acao) {
                                                    if (acao == 'editar') {
                                                      context.push('${AppRoutes.servicoEditar}/${s.id}');
                                                    } else if (acao == 'excluir') {
                                                      _confirmarExclusao(context, ref, s.id);
                                                    }
                                                  },
                                                  itemBuilder: (ctx) => [
                                                    const PopupMenuItem(
                                                      value: 'editar',
                                                      child: Row(
                                                        children: [
                                                          Icon(Icons.edit_outlined, size: 18, color: _primaryColor),
                                                          SizedBox(width: 8),
                                                          Text('Editar'),
                                                        ],
                                                      ),
                                                    ),
                                                    PopupMenuItem(
                                                      value: 'excluir',
                                                      child: Row(
                                                        children: [
                                                          Icon(Icons.delete_outline, size: 18, color: Colors.red.shade700),
                                                          const SizedBox(width: 8),
                                                          Text('Excluir', style: TextStyle(color: Colors.red.shade700)),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ModalReajusteLote extends StatefulWidget {
  const _ModalReajusteLote({required this.servicos, required this.ref});
  final List<Servico> servicos;
  final WidgetRef ref;

  @override
  State<_ModalReajusteLote> createState() => _ModalReajusteLoteState();
}

class _ModalReajusteLoteState extends State<_ModalReajusteLote> {
  static const Color _primaryColor = Color(0xFF3A4E40);
  static const Color _lightAccent = Color(0xFFE8EFEA);
  static const Color _borderAccent = Color(0xFFB5C4B9);

  late Set<String> _selecionados;
  final _valorController = TextEditingController();
  String _tipoReajuste = 'PERCENTUAL'; // 'PERCENTUAL' ou 'VALOR_FIXO'
  bool _processando = false;

  @override
  void initState() {
    super.initState();
    _selecionados = widget.servicos.map((s) => s.id).toSet();
  }

  @override
  void dispose() {
    _valorController.dispose();
    super.dispose();
  }

  double? _parseEntrada() {
    final texto = _valorController.text.trim().replaceAll(',', '.');
    return double.tryParse(texto);
  }

  double _calcularNovoValor(double valorAtual, double ajuste) {
    final double resultado = _tipoReajuste == 'PERCENTUAL'
        ? valorAtual * (1 + (ajuste / 100))
        : valorAtual + ajuste;
    final double protegido = resultado < 0 ? 0.0 : resultado;
    return double.parse(protegido.toStringAsFixed(2));
  }

  String _formatarReal(double valor) {
    return 'R\$ ${valor.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  Future<void> _aplicarReajuste() async {
    final ajuste = _parseEntrada();

    if (ajuste == null || ajuste == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _tipoReajuste == 'PERCENTUAL'
                ? 'Digite uma porcentagem válida (ex: 10 ou -5).'
                : 'Digite o valor a acrescentar (ex: 15 ou 10,50).',
          ),
        ),
      );
      return;
    }

    if (_selecionados.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione pelo menos um serviço para reajustar.')),
      );
      return;
    }

    setState(() => _processando = true);

    try {
      final notifier = widget.ref.read(servicoControllerProvider.notifier);

      for (final servico in widget.servicos) {
        if (_selecionados.contains(servico.id)) {
          final valorArredondado = _calcularNovoValor(servico.valor, ajuste);
          final atualizado = servico.copyWith(valor: valorArredondado);
          await notifier.salvar(atualizado);
        }
      }

      if (mounted) {
        Navigator.pop(context);
        final descricaoAjuste = _tipoReajuste == 'PERCENTUAL'
            ? '${ajuste > 0 ? '+' : ''}${ajuste.toStringAsFixed(ajuste % 1 == 0 ? 0 : 1).replaceAll('.', ',')}%'
            : '${ajuste > 0 ? '+' : '-'}${_formatarReal(ajuste.abs())}';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Reajuste de $descricaoAjuste aplicado a ${_selecionados.length} serviço(s)!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao aplicar reajuste: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _processando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ajusteDigitado = _parseEntrada();
    final temAjusteValido = ajusteDigitado != null && ajusteDigitado != 0;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text('Reajuste em Lote', style: TextStyle(fontWeight: FontWeight.bold, color: _primaryColor)),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Seletor: Porcentagem (%) ou Valor a mais (R$)
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: _lightAccent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderAccent),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(9),
                      onTap: () {
                        setState(() {
                          _tipoReajuste = 'PERCENTUAL';
                          _valorController.clear();
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: _tipoReajuste == 'PERCENTUAL' ? _primaryColor : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          'Porcentagem (%)',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: _tipoReajuste == 'PERCENTUAL' ? Colors.white : _primaryColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(9),
                      onTap: () {
                        setState(() {
                          _tipoReajuste = 'VALOR_FIXO';
                          _valorController.clear();
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: _tipoReajuste == 'VALOR_FIXO' ? _primaryColor : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          'Valor a mais (R\$)',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: _tipoReajuste == 'VALOR_FIXO' ? Colors.white : _primaryColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            TextField(
              controller: _valorController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: _tipoReajuste == 'PERCENTUAL' ? 'Porcentagem (%)' : 'Valor a acrescentar (R\$)',
                hintText: _tipoReajuste == 'PERCENTUAL' ? 'Ex: 10 (Aumento) ou -5 (Desconto)' : 'Ex: 15 (soma R\$ 15 ao atual)',
                prefixIcon: Icon(
                  _tipoReajuste == 'PERCENTUAL' ? Icons.percent : Icons.attach_money,
                  color: _primaryColor,
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _primaryColor, width: 1.5),
                ),
              ),
              keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
            ),
            const SizedBox(height: 14),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Serviços afetados:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (_selecionados.length == widget.servicos.length) {
                        _selecionados.clear();
                      } else {
                        _selecionados = widget.servicos.map((s) => s.id).toSet();
                      }
                    });
                  },
                  child: Text(
                    _selecionados.length == widget.servicos.length ? 'Desmarcar todos' : 'Marcar todos',
                    style: const TextStyle(color: _primaryColor, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ],
            ),

            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: widget.servicos.length,
                itemBuilder: (context, index) {
                  final s = widget.servicos[index];
                  final selecionado = _selecionados.contains(s.id);
                  final novoValorPreview = temAjusteValido ? _calcularNovoValor(s.valor, ajusteDigitado) : null;

                  return CheckboxListTile(
                    dense: true,
                    activeColor: _primaryColor,
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.nome, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: (selecionado && novoValorPreview != null)
                        ? Text(
                            '${_formatarReal(s.valor)} → ${_formatarReal(novoValorPreview)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: novoValorPreview >= s.valor ? Colors.green.shade700 : Colors.orange.shade800,
                            ),
                          )
                        : Text('Valor atual: ${_formatarReal(s.valor)}'),
                    value: selecionado,
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _selecionados.add(s.id);
                        } else {
                          _selecionados.remove(s.id);
                        }
                      });
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _processando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _primaryColor),
          onPressed: _processando ? null : _aplicarReajuste,
          child: _processando
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Aplicar Reajuste'),
        ),
      ],
    );
  }
}
