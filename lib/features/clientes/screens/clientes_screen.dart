import 'dart:js_interop';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/storage/whatsapp_service.dart';
import '../controllers/cliente_controller.dart';
import '../models/cliente.dart';

@JS('window.open')
external void _abrirUrlWeb(String url, String target);

typedef _ListaServicosHistorico = List<_ServicoHistoricoItem>;

class _ServicoHistoricoItem {
  const _ServicoHistoricoItem({required this.data, required this.servico});

  final DateTime data;
  final String servico;
}

class ClientesScreen extends ConsumerStatefulWidget {
  const ClientesScreen({super.key});

  @override
  ConsumerState<ClientesScreen> createState() => _ClientesScreenState();
}

class _ClientesScreenState extends ConsumerState<ClientesScreen> with SingleTickerProviderStateMixin {
  // 🎨 IDENTIDADE VISUAL (VERDE SÁLVIA)
  static const Color _primaryColor = Color(0xFF3A4E40);
  static const Color _lightAccent = Color(0xFFE8EFEA);
  static const Color _borderAccent = Color(0xFFB5C4B9);

  late TabController _tabController;
  final TextEditingController _buscaController = TextEditingController();

  String _filtroTop = 'faturamento';
  String _filtroTempoTop = 'sempre';
  String _filtroTodos = 'todos'; // todos, recentes, ativas, vip, retorno, aniversarios
  String _ordenacaoTodos = 'nome'; // nome, ultima_visita, mais_visitas
  String _filtroRetencao = 'todos_risco'; // todos_risco, 20, 30, 31_mais

  List<String> _clientesComAgendamentoPendente = [];
  Map<String, int> _visitasSempre = {};
  Map<String, double> _gastosSempre = {};
  Map<String, int> _visitasAnoAtual = {};
  Map<String, double> _gastosAnoAtual = {};
  Map<String, int> _visitas6Meses = {};
  Map<String, double> _gastos6Meses = {};
  Map<String, DateTime> _ultimaVisitaPorCliente = {};
  Map<String, String> _ultimosServicosPorCliente = {};
  bool _carregandoMetricas = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _carregarMetricasAgendamentos();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _buscaController.dispose();
    super.dispose();
  }

  // 🎯 MOTOR MATEMÁTICO E HISTÓRICO UNIFICADO (1 única leitura no Firestore)
  Future<void> _carregarMetricasAgendamentos() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('agendamentos')
          .where('status', whereIn: ['pendente', 'confirmado', 'concluido'])
          .get();

      final Set<String> setPendentes = {};
      final Map<String, int> vSempre = {};
      final Map<String, double> gSempre = {};
      final Map<String, int> vAnoAtual = {};
      final Map<String, double> gAnoAtual = {};
      final Map<String, int> v6Meses = {};
      final Map<String, double> g6Meses = {};
      final Map<String, DateTime> ultimasVisitas = {};
      final Map<String, _ListaServicosHistorico> servicosConcluidos = {};

      final hoje = DateTime.now();

      for (final doc in snap.docs) {
        final data = doc.data();
        if (!data.containsKey('clienteId')) continue;

        final cId = data['clienteId'].toString();
        final status = data['status']?.toString().toLowerCase() ?? '';

        // 🛡️ PARSE BLINDADO DO VALOR FINANCEIRO (Aceita Int, Double ou String)
        double valor = 0.0;
        final rawValor = data['valor'];
        if (rawValor != null) {
          if (rawValor is num) {
            valor = rawValor.toDouble();
          } else if (rawValor is String) {
            valor = double.tryParse(rawValor.replaceAll(',', '.')) ?? 0.0;
          }
        }

        // 🛡️ PARSE BLINDADO DA DATA (Timestamp do Firebase vs ISO String)
        DateTime? dataParsed;
        final rawData = data['data'];
        if (rawData != null) {
          if (rawData is Timestamp) {
            dataParsed = rawData.toDate();
          } else if (rawData is String) {
            dataParsed = DateTime.tryParse(rawData);
          }
        }
        final dataAgendamento = dataParsed ?? DateTime(2000);

        if (status == 'pendente' || status == 'confirmado') {
          setPendentes.add(cId);
        }

        if (status == 'confirmado' || status == 'concluido') {
          // Histórico Completo
          vSempre[cId] = (vSempre[cId] ?? 0) + 1;
          gSempre[cId] = (gSempre[cId] ?? 0.0) + valor;

          // Última visita real calculada sem N+1 leituras
          if (dataParsed != null) {
            final atualMaisRecente = ultimasVisitas[cId];
            if (atualMaisRecente == null || dataParsed.isAfter(atualMaisRecente)) {
              ultimasVisitas[cId] = dataParsed;
            }
          }

          // Últimos procedimentos concluídos para aba Retenção
          if (status == 'concluido') {
            final servicoNome = data['servico']?.toString().trim() ?? '';
            if (servicoNome.isNotEmpty) {
              servicosConcluidos.putIfAbsent(cId, () => []).add(
                _ServicoHistoricoItem(data: dataAgendamento, servico: servicoNome),
              );
            }
          }

          // Filtro: Ano Atual
          if (dataAgendamento.year == hoje.year) {
            vAnoAtual[cId] = (vAnoAtual[cId] ?? 0) + 1;
            gAnoAtual[cId] = (gAnoAtual[cId] ?? 0.0) + valor;
          }

          // Filtro: Últimos 6 Meses
          final diffMeses = (hoje.year - dataAgendamento.year) * 12 + hoje.month - dataAgendamento.month;
          if (diffMeses <= 6 && diffMeses >= 0) {
            v6Meses[cId] = (v6Meses[cId] ?? 0) + 1;
            g6Meses[cId] = (g6Meses[cId] ?? 0.0) + valor;
          }
        }
      }

      final Map<String, String> resumoUltimosServicos = {};
      servicosConcluidos.forEach((cId, itens) {
        itens.sort((a, b) => b.data.compareTo(a.data));
        final nomes = itens.take(2).map((e) => e.servico).toList();
        resumoUltimosServicos[cId] = nomes.join(', ');
      });

      if (mounted) {
        setState(() {
          _clientesComAgendamentoPendente = setPendentes.toList();
          _visitasSempre = vSempre;
          _gastosSempre = gSempre;
          _visitasAnoAtual = vAnoAtual;
          _gastosAnoAtual = gAnoAtual;
          _visitas6Meses = v6Meses;
          _gastos6Meses = g6Meses;
          _ultimaVisitaPorCliente = ultimasVisitas;
          _ultimosServicosPorCliente = resumoUltimosServicos;
          _carregandoMetricas = false;
        });
      }
    } catch (e) {
      debugPrint('Erro no motor de métricas dinâmicas: $e');
      if (mounted) {
        setState(() => _carregandoMetricas = false);
      }
    }
  }

  String _formatarTelefone(String raw) {
    final digitos = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitos.length == 11) {
      return '(${digitos.substring(0, 2)}) ${digitos.substring(2, 7)}-${digitos.substring(7)}';
    }
    if (digitos.length == 10) {
      return '(${digitos.substring(0, 2)}) ${digitos.substring(2, 6)}-${digitos.substring(6)}';
    }
    return raw.trim().isEmpty ? 'Sem telefone' : raw;
  }

  String _obterIniciais(String nome) {
    final partes = nome.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (partes.isEmpty) return '?';
    if (partes.length == 1) {
      return partes.first.substring(0, partes.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${partes.first[0]}${partes.last[0]}'.toUpperCase();
  }

  DateTime? _obterUltimaVisita(Cliente c) {
    final calc = _ultimaVisitaPorCliente[c.id];
    if (calc != null && c.ultimaVisita != null) {
      return calc.isAfter(c.ultimaVisita!) ? calc : c.ultimaVisita;
    }
    return calc ?? c.ultimaVisita;
  }

  int _obterVisitasTotais(Cliente c) {
    final vCalc = _visitasSempre[c.id] ?? 0;
    return vCalc > c.totalVisitas ? vCalc : c.totalVisitas;
  }

  int _diasDesdeUltimaRef(Cliente c, DateTime hojeZerado) {
    final dataRef = _obterUltimaVisita(c) ?? c.createdAt;
    final refZerada = DateTime(dataRef.year, dataRef.month, dataRef.day);
    return hojeZerado.difference(refZerada).inDays;
  }

  String _statusCliente(Cliente c, DateTime hojeZerado, Set<String> idsVip) {
    final dias = _diasDesdeUltimaRef(c, hojeZerado);
    final visitas = _obterVisitasTotais(c);
    final pendente = _clientesComAgendamentoPendente.contains(c.id);

    if (idsVip.contains(c.id)) return 'VIP';
    if (dias > 31 && !pendente) return 'Inativa';
    if (dias >= 20 && !pendente) return 'Retorno';
    if (visitas == 0 && hojeZerado.difference(DateTime(c.createdAt.year, c.createdAt.month, c.createdAt.day)).inDays <= 14) {
      return 'Nova';
    }
    return 'Ativa';
  }

  void _abrirWhatsAppDireto(Cliente cliente) {
    var digitos = cliente.telefone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cliente sem telefone cadastrado.')),
      );
      return;
    }
    if (digitos.length <= 11 && !digitos.startsWith('55')) {
      digitos = '55$digitos';
    }
    final primeiroNome = cliente.nome.trim().split(' ').first;
    final saudacao = 'Olá, $primeiroNome! Tudo bem? ✨';
    final url = 'https://wa.me/$digitos?text=${Uri.encodeComponent(saudacao)}';
    try {
      _abrirUrlWeb(url, '_blank');
    } catch (_) {
      Clipboard.setData(ClipboardData(text: cliente.telefone));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Telefone copiado para a área de transferência!')),
      );
    }
  }

  int _contarFiltrosAtivosTodos() {
    int total = 0;
    if (_filtroTodos != 'todos') total++;
    if (_ordenacaoTodos != 'nome') total++;
    return total;
  }

  String _rotuloFiltroTodos() {
    switch (_filtroTodos) {
      case 'recentes':
        return 'Recentes (7d)';
      case 'ativas':
        return 'Ativas';
      case 'vip':
        return '★ VIP';
      case 'retorno':
        return 'Retorno / Inativas';
      case 'aniversarios':
        return 'Aniversários do mês';
      default:
        return 'Todas';
    }
  }

  String _rotuloOrdenacaoTodos() {
    if (_ordenacaoTodos == 'ultima_visita') return 'Última visita';
    if (_ordenacaoTodos == 'mais_visitas') return 'Mais visitas';
    return 'Nome (A-Z)';
  }

  String _rotuloFiltroRetencao() {
    if (_filtroRetencao == '20') return '20 a 29 dias';
    if (_filtroRetencao == '30') return '30 dias';
    if (_filtroRetencao == '31_mais') return '+ de 31 dias';
    return 'Risco Geral';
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

  void _abrirModalFiltrosTodos() {
    String tempPerfil = _filtroTodos;
    String tempOrdem = _ordenacaoTodos;

    final opcoesPerfil = [
      {'id': 'todos', 'label': 'Mostrar Todas'},
      {'id': 'ativas', 'label': 'Ativas'},
      {'id': 'vip', 'label': '★ VIP'},
      {'id': 'retorno', 'label': 'Retorno / Inativas'},
      {'id': 'aniversarios', 'label': 'Aniversários do Mês'},
      {'id': 'recentes', 'label': 'Cadastradas Recentemente'},
    ];

    final opcoesOrdem = [
      {'id': 'nome', 'label': 'Nome (A-Z)'},
      {'id': 'ultima_visita', 'label': 'Última Visita'},
      {'id': 'mais_visitas', 'label': 'Mais Visitas'},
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
                          'Filtrar Clientes',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _primaryColor),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.black54),
                          onPressed: () => Navigator.pop(modalContext),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    const Text('Perfil / Situação', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: opcoesPerfil.map((op) {
                        final id = op['id']!;
                        final label = op['label']!;
                        final isSelected = tempPerfil == id;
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
                            if (selected) setModalState(() => tempPerfil = id);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),

                    const Text('Ordenar por', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: opcoesOrdem.map((op) {
                        final id = op['id']!;
                        final label = op['label']!;
                        final isSelected = tempOrdem == id;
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
                            if (selected) setModalState(() => tempOrdem = id);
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
                                tempPerfil = 'todos';
                                tempOrdem = 'nome';
                              });
                              setState(() {
                                _filtroTodos = 'todos';
                                _ordenacaoTodos = 'nome';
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
                                _filtroTodos = tempPerfil;
                                _ordenacaoTodos = tempOrdem;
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

  void _abrirModalFiltrosRetencao() {
    String tempRetencao = _filtroRetencao;

    final opcoes = [
      {'id': 'todos_risco', 'label': 'Risco Geral (20+ dias)'},
      {'id': '20', 'label': '🟡 20 a 29 Dias'},
      {'id': '30', 'label': '🟠 30 a 31 Dias'},
      {'id': '31_mais', 'label': '🔴 + de 31 Dias'},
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
              child: Padding(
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
                          'Filtrar Retenção',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _primaryColor),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.black54),
                          onPressed: () => Navigator.pop(modalContext),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text('Tempo sem visitar', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: opcoes.map((op) {
                        final id = op['id']!;
                        final label = op['label']!;
                        final isSelected = tempRetencao == id;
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
                            if (selected) setModalState(() => tempRetencao = id);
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
                              setModalState(() => tempRetencao = 'todos_risco');
                              setState(() => _filtroRetencao = 'todos_risco');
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
                              setState(() => _filtroRetencao = tempRetencao);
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

  Widget _buildMiniKpiCard({
    required IconData icone,
    required Color corIcone,
    required String titulo,
    required String valor,
    required Color corFundo,
    required Color corBorda,
    required Color corTextoValor,
    required bool selecionado,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: corFundo,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selecionado ? _primaryColor : corBorda,
              width: selecionado ? 1.8 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icone, size: 18, color: corIcone),
              const SizedBox(height: 6),
              Text(
                titulo,
                style: TextStyle(fontSize: 10.5, color: Colors.grey.shade700, fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  valor,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: corTextoValor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentedTabs() {
    Widget tabItem(int index, String label) {
      final selecionado = _tabController.index == index;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            _tabController.animateTo(index);
            setState(() {});
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selecionado ? _primaryColor : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selecionado ? FontWeight.bold : FontWeight.w600,
                color: selecionado ? Colors.white : _primaryColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _lightAccent,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _borderAccent.withOpacity(0.7)),
      ),
      child: Row(
        children: [
          tabItem(0, 'Todos'),
          tabItem(1, 'Retenção'),
          tabItem(2, 'Top Clientes'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final clientesAsync = ref.watch(clienteControllerProvider);
    final moeda = NumberFormat.simpleCurrency(locale: 'pt_BR');

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAF9),
      appBar: AppBar(
        toolbarHeight: 54,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: const Color(0xFFF9FAF9),
        titleSpacing: 16,
        title: const Text(
          'Clientes',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: _primaryColor),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                  minimumSize: const Size(0, 36),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                onPressed: () => context.push(AppRoutes.clienteNovo),
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Nova', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
              ),
            ),
          ),
        ],
      ),
      body: clientesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _primaryColor)),
        error: (e, _) => Center(child: Text('Erro ao carregar clientes: $e')),
        data: (todosClientes) {
          final hoje = DateTime.now();
          final hojeZerado = DateTime(hoje.year, hoje.month, hoje.day);

          // 🛡️ SISTEMA DE HERANÇA PARA CLIENTES ANTIGAS
          Map<String, int> mapaVisitasAtivo;
          Map<String, double> mapaGastosAtivo;

          final Map<String, int> mapaVisitasSempreFinal = {};
          final Map<String, double> mapaGastosSempreFinal = {};
          for (final c in todosClientes) {
            final vCalc = _visitasSempre[c.id] ?? 0;
            final gCalc = _gastosSempre[c.id] ?? 0.0;
            mapaVisitasSempreFinal[c.id] = vCalc > c.totalVisitas ? vCalc : c.totalVisitas;
            mapaGastosSempreFinal[c.id] = gCalc > c.totalGasto ? gCalc : c.totalGasto;
          }

          if (_filtroTempoTop == 'ano_atual') {
            mapaVisitasAtivo = _visitasAnoAtual;
            mapaGastosAtivo = _gastosAnoAtual;
          } else if (_filtroTempoTop == '6_meses') {
            mapaVisitasAtivo = _visitas6Meses;
            mapaGastosAtivo = _gastos6Meses;
          } else {
            mapaVisitasAtivo = mapaVisitasSempreFinal;
            mapaGastosAtivo = mapaGastosSempreFinal;
          }

          // Top clientes para selo ★ VIP (Top 10 por gasto histórico com >= 3 visitas)
          final rankingVip = List<Cliente>.from(
            todosClientes.where((c) => (mapaVisitasSempreFinal[c.id] ?? 0) >= 3),
          );
          rankingVip.sort((a, b) => (mapaGastosSempreFinal[b.id] ?? 0.0).compareTo(mapaGastosSempreFinal[a.id] ?? 0.0));
          final Set<String> idsVip = rankingVip.take(10).map((c) => c.id).toSet();

          final topClientes = List<Cliente>.from(todosClientes.where((c) {
            final v = mapaVisitasAtivo[c.id] ?? 0;
            return v > 0;
          }));

          if (_filtroTop == 'faturamento') {
            topClientes.sort((a, b) {
              final gA = mapaGastosAtivo[a.id] ?? 0.0;
              final gB = mapaGastosAtivo[b.id] ?? 0.0;
              return gB.compareTo(gA);
            });
          } else {
            topClientes.sort((a, b) {
              final vA = mapaVisitasAtivo[a.id] ?? 0;
              final vB = mapaVisitasAtivo[b.id] ?? 0;
              return vB.compareTo(vA);
            });
          }

          final List<Cliente> clientesEmRisco = [];
          for (final c in todosClientes) {
            final dias = _diasDesdeUltimaRef(c, hojeZerado);
            if (dias >= 20 && !_clientesComAgendamentoPendente.contains(c.id)) {
              clientesEmRisco.add(c);
            }
          }
          clientesEmRisco.sort((a, b) {
            final dataA = _obterUltimaVisita(a) ?? a.createdAt;
            final dataB = _obterUltimaVisita(b) ?? b.createdAt;
            return dataA.compareTo(dataB);
          });

          final totalAniversariantesMes = todosClientes.where((c) {
            return c.aniversario != null && c.aniversario!.month == hoje.month;
          }).length;

          return Column(
            children: [
              // 📊 3 MINI-CARDS CLICÁVEIS DE CRM (OPÇÃO 2)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildMiniKpiCard(
                        icone: Icons.people_outline,
                        corIcone: _primaryColor,
                        titulo: 'Total',
                        valor: '${todosClientes.length} clientes',
                        corFundo: Colors.white,
                        corBorda: _borderAccent,
                        corTextoValor: const Color(0xFF1F2A22),
                        selecionado: _tabController.index == 0 && _filtroTodos == 'todos',
                        onTap: () {
                          _tabController.animateTo(0);
                          setState(() => _filtroTodos = 'todos');
                        },
                      ),
                      const SizedBox(width: 8),
                      _buildMiniKpiCard(
                        icone: Icons.timer_outlined,
                        corIcone: Colors.orange.shade800,
                        titulo: 'Retorno +20d',
                        valor: '${clientesEmRisco.length} chamar',
                        corFundo: Colors.orange.shade50,
                        corBorda: Colors.orange.shade200,
                        corTextoValor: Colors.orange.shade900,
                        selecionado: _tabController.index == 1,
                        onTap: () {
                          _tabController.animateTo(1);
                          setState(() {});
                        },
                      ),
                      const SizedBox(width: 8),
                      _buildMiniKpiCard(
                        icone: Icons.cake_outlined,
                        corIcone: _primaryColor,
                        titulo: 'Aniversários',
                        valor: '$totalAniversariantesMes no mês',
                        corFundo: _lightAccent,
                        corBorda: _borderAccent,
                        corTextoValor: _primaryColor,
                        selecionado: _tabController.index == 0 && _filtroTodos == 'aniversarios',
                        onTap: () {
                          _tabController.animateTo(0);
                          setState(() => _filtroTodos = 'aniversarios');
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // 🧭 SELETOR SEGMENTADO DE ABAS
              _buildSegmentedTabs(),
              const SizedBox(height: 10),

              // 📱 CONTEÚDO DAS 3 ABAS
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _construirAbaTodos(todosClientes, moeda, hojeZerado, idsVip),
                    _construirAbaRetencao(clientesEmRisco, hojeZerado),
                    _construirAbaTopClientes(topClientes, moeda, mapaVisitasAtivo, mapaGastosAtivo),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _construirAbaTodos(List<Cliente> listaBase, NumberFormat moeda, DateTime hojeZerado, Set<String> idsVip) {
    final hoje = DateTime.now();

    final filtradosPorPerfil = listaBase.where((c) {
      if (_filtroTodos == 'recentes') {
        return hoje.difference(c.createdAt).inDays <= 7;
      }
      if (_filtroTodos == 'aniversarios') {
        return c.aniversario != null && c.aniversario!.month == hoje.month;
      }
      if (_filtroTodos == 'vip') {
        return idsVip.contains(c.id);
      }
      if (_filtroTodos == 'ativas') {
        final st = _statusCliente(c, hojeZerado, idsVip);
        return st == 'Ativa' || st == 'VIP' || st == 'Nova';
      }
      if (_filtroTodos == 'retorno') {
        final st = _statusCliente(c, hojeZerado, idsVip);
        return st == 'Retorno' || st == 'Inativa';
      }
      return true;
    }).toList();

    final textoBusca = _buscaController.text.trim().toLowerCase();
    final buscaDigitos = textoBusca.replaceAll(RegExp(r'[^0-9]'), '');

    final listaFinal = textoBusca.isEmpty
        ? filtradosPorPerfil
        : filtradosPorPerfil.where((c) {
            final matchNome = c.nome.toLowerCase().contains(textoBusca);
            final telDigitos = c.telefone.replaceAll(RegExp(r'[^0-9]'), '');
            final matchTel = c.telefone.toLowerCase().contains(textoBusca) ||
                (buscaDigitos.isNotEmpty && telDigitos.contains(buscaDigitos));
            return matchNome || matchTel;
          }).toList();

    if (_ordenacaoTodos == 'ultima_visita') {
      listaFinal.sort((a, b) {
        final da = _obterUltimaVisita(a) ?? DateTime(1990);
        final db = _obterUltimaVisita(b) ?? DateTime(1990);
        return db.compareTo(da);
      });
    } else if (_ordenacaoTodos == 'mais_visitas') {
      listaFinal.sort((a, b) => _obterVisitasTotais(b).compareTo(_obterVisitasTotais(a)));
    } else {
      listaFinal.sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
    }

    final filtrosAtivos = _contarFiltrosAtivosTodos();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
                    hintText: 'Buscar cliente...',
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
                  onPressed: _abrirModalFiltrosTodos,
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
                if (_filtroTodos != 'todos')
                  _buildChipFiltroAtivo(_rotuloFiltroTodos(), () {
                    setState(() => _filtroTodos = 'todos');
                  }),
                if (_ordenacaoTodos != 'nome')
                  _buildChipFiltroAtivo(_rotuloOrdenacaoTodos(), () {
                    setState(() => _ordenacaoTodos = 'nome');
                  }),
              ],
            ),
          ),

        // 📋 LISTA DE CLIENTES (OPÇÃO 2 CRM)
        Expanded(
          child: listaFinal.isEmpty
              ? const Center(child: Text('Nenhuma cliente encontrada.', style: TextStyle(color: Colors.grey)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  itemCount: listaFinal.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final cliente = listaFinal[index];
                    final status = _statusCliente(cliente, hojeZerado, idsVip);
                    final visitas = _obterVisitasTotais(cliente);
                    final ultimaVisita = _obterUltimaVisita(cliente);
                    final dataFmt = ultimaVisita != null
                        ? DateFormat('dd/MM/yyyy').format(ultimaVisita)
                        : (_carregandoMetricas ? 'Carregando...' : 'Sem visitas');
                    final ehAniversarianteMes = cliente.aniversario != null && cliente.aniversario!.month == hoje.month;

                    Color badgeBg = Colors.green.shade50;
                    Color badgeTxt = Colors.green.shade800;
                    Color dotColor = Colors.green.shade600;
                    String badgeLabel = 'Ativa';

                    if (status == 'VIP') {
                      badgeBg = Colors.amber.shade100;
                      badgeTxt = Colors.amber.shade900;
                      dotColor = Colors.amber.shade700;
                      badgeLabel = '★ VIP';
                    } else if (status == 'Retorno') {
                      badgeBg = Colors.orange.shade100;
                      badgeTxt = Colors.orange.shade900;
                      dotColor = Colors.orange.shade700;
                      badgeLabel = 'Retorno';
                    } else if (status == 'Inativa') {
                      badgeBg = Colors.grey.shade200;
                      badgeTxt = Colors.grey.shade800;
                      dotColor = Colors.red.shade400;
                      badgeLabel = 'Inativa';
                    } else if (status == 'Nova') {
                      badgeBg = _lightAccent;
                      badgeTxt = _primaryColor;
                      dotColor = _primaryColor;
                      badgeLabel = 'Nova';
                    }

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
                        onTap: () => context.push('${AppRoutes.clienteHistorico}/${cliente.id}'),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
                          child: Row(
                            children: [
                              // Avatar com iniciais e indicador de status
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundColor: _lightAccent,
                                    child: Text(
                                      _obterIniciais(cliente.nome),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: _primaryColor,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    right: -1,
                                    bottom: -1,
                                    child: Container(
                                      width: 14,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        color: dotColor,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 1.8),
                                      ),
                                      child: status == 'VIP'
                                          ? const Icon(Icons.star, size: 9, color: Colors.white)
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 12),

                              // Dados da cliente
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            cliente.nome,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14.5,
                                              color: Color(0xFF1F2A22),
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: badgeBg,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            badgeLabel,
                                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: badgeTxt),
                                          ),
                                        ),
                                        if (ehAniversarianteMes) ...[
                                          const SizedBox(width: 4),
                                          const Text('🎂', style: TextStyle(fontSize: 11)),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${_formatarTelefone(cliente.telefone)} • $visitas ${visitas == 1 ? 'visita' : 'visitas'}',
                                      style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700, fontWeight: FontWeight.w500),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Última: $dataFmt',
                                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),

                              // Ações rápidas: WhatsApp + Histórico + Editar
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    borderRadius: BorderRadius.circular(18),
                                    onTap: () => _abrirWhatsAppDireto(cliente),
                                    child: Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: Colors.green.shade600,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.wechat, color: Colors.white, size: 19),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () => context.push('${AppRoutes.clienteHistorico}/${cliente.id}'),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                                      decoration: BoxDecoration(
                                        color: _lightAccent,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: _borderAccent),
                                      ),
                                      child: const Text(
                                        'Histórico',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: _primaryColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(minWidth: 130),
                                    icon: Icon(Icons.more_vert, size: 19, color: Colors.grey.shade600),
                                    onSelected: (acao) {
                                      if (acao == 'editar') {
                                        context.push('${AppRoutes.clienteEditar}/${cliente.id}');
                                      } else if (acao == 'historico') {
                                        context.push('${AppRoutes.clienteHistorico}/${cliente.id}');
                                      } else if (acao == 'whatsapp') {
                                        _abrirWhatsAppDireto(cliente);
                                      }
                                    },
                                    itemBuilder: (ctx) => const [
                                      PopupMenuItem(
                                        value: 'editar',
                                        child: Row(
                                          children: [
                                            Icon(Icons.edit_outlined, size: 18, color: _primaryColor),
                                            SizedBox(width: 8),
                                            Text('Editar cadastro'),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'historico',
                                        child: Row(
                                          children: [
                                            Icon(Icons.history, size: 18, color: _primaryColor),
                                            SizedBox(width: 8),
                                            Text('Ver histórico'),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'whatsapp',
                                        child: Row(
                                          children: [
                                            Icon(Icons.wechat, size: 18, color: Colors.green),
                                            SizedBox(width: 8),
                                            Text('Chamar no WhatsApp'),
                                          ],
                                        ),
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
  }

  Widget _construirAbaTopClientes(
    List<Cliente> listaTop,
    NumberFormat moeda,
    Map<String, int> mapaVisitas,
    Map<String, double> mapaGastos,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderAccent),
            ),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'faturamento', label: Text('🏆 Maior Gasto', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
                ButtonSegment(value: 'frequencia', label: Text('🔄 Mais Visitas', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
              ],
              selected: {_filtroTop},
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: _lightAccent,
                foregroundColor: _primaryColor,
                selectedForegroundColor: _primaryColor,
                side: BorderSide.none,
              ),
              onSelectionChanged: (set) => setState(() => _filtroTop = set.first),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(
                    'Todo Histórico',
                    style: TextStyle(
                      fontSize: 12,
                      color: _filtroTempoTop == 'sempre' ? Colors.white : Colors.black87,
                      fontWeight: _filtroTempoTop == 'sempre' ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  selected: _filtroTempoTop == 'sempre',
                  showCheckmark: false,
                  selectedColor: _primaryColor,
                  backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: _filtroTempoTop == 'sempre' ? _primaryColor : _borderAccent),
                  ),
                  onSelected: (val) => setState(() => _filtroTempoTop = 'sempre'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(
                    'Últimos 6 Meses',
                    style: TextStyle(
                      fontSize: 12,
                      color: _filtroTempoTop == '6_meses' ? Colors.white : Colors.black87,
                      fontWeight: _filtroTempoTop == '6_meses' ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  selected: _filtroTempoTop == '6_meses',
                  showCheckmark: false,
                  selectedColor: _primaryColor,
                  backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: _filtroTempoTop == '6_meses' ? _primaryColor : _borderAccent),
                  ),
                  onSelected: (val) => setState(() => _filtroTempoTop = '6_meses'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(
                    'Ano Atual',
                    style: TextStyle(
                      fontSize: 12,
                      color: _filtroTempoTop == 'ano_atual' ? Colors.white : Colors.black87,
                      fontWeight: _filtroTempoTop == 'ano_atual' ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  selected: _filtroTempoTop == 'ano_atual',
                  showCheckmark: false,
                  selectedColor: _primaryColor,
                  backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: _filtroTempoTop == 'ano_atual' ? _primaryColor : _borderAccent),
                  ),
                  onSelected: (val) => setState(() => _filtroTempoTop = 'ano_atual'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: listaTop.isEmpty
                ? Center(child: Text('Nenhum agendamento confirmado no período.', style: TextStyle(color: Colors.grey.shade600)))
                : ListView.builder(
                    itemCount: listaTop.length,
                    itemBuilder: (context, index) {
                      final cliente = listaTop[index];
                      final rank = index + 1;
                      final gasto = mapaGastos[cliente.id] ?? 0.0;
                      final visitas = mapaVisitas[cliente.id] ?? 0;
                      final Widget rankBadge = rank == 1
                          ? const Text('🥇', style: TextStyle(fontSize: 30))
                          : rank == 2
                              ? const Text('🥈', style: TextStyle(fontSize: 30))
                              : rank == 3
                                  ? const Text('🥉', style: TextStyle(fontSize: 30))
                                  : CircleAvatar(
                                      radius: 16,
                                      backgroundColor: _lightAccent,
                                      child: Text('$rankº', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _primaryColor)),
                                    );
                      final bool isGasto = _filtroTop == 'faturamento';

                      return Card(
                        elevation: rank <= 3 ? 1 : 0,
                        margin: const EdgeInsets.only(bottom: 10),
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: rank <= 3 ? _primaryColor.withOpacity(0.55) : _borderAccent),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => context.push('${AppRoutes.clienteHistorico}/${cliente.id}'),
                          child: Container(
                            decoration: rank <= 3
                                ? BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    gradient: LinearGradient(
                                      colors: [Colors.amber.shade50.withOpacity(0.55), Colors.white],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                  )
                                : null,
                            padding: const EdgeInsets.all(14.0),
                            child: Row(
                              children: [
                                rankBadge,
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        cliente.nome,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: rank <= 3 ? _primaryColor : Colors.black87,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _formatarTelefone(cliente.telefone),
                                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      isGasto ? moeda.format(gasto) : '$visitas visitas',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: isGasto ? Colors.green.shade700 : _primaryColor,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      isGasto ? '🔄 $visitas visitas' : '💰 ${moeda.format(gasto)}',
                                      style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold),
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
      ),
    );
  }

  Widget _construirAbaRetencao(List<Cliente> listaBase, DateTime hojeZerado) {
    final filtradosPorChip = listaBase.where((c) {
      final dias = _diasDesdeUltimaRef(c, hojeZerado);
      if (_filtroRetencao == '20') return dias >= 20 && dias <= 29;
      if (_filtroRetencao == '30') return dias == 30 || dias == 31;
      if (_filtroRetencao == '31_mais') return dias > 31;
      return true;
    }).toList();

    final textoBusca = _buscaController.text.trim().toLowerCase();
    final buscaDigitos = textoBusca.replaceAll(RegExp(r'[^0-9]'), '');

    final listaFinal = textoBusca.isEmpty
        ? filtradosPorChip
        : filtradosPorChip.where((c) {
            final matchNome = c.nome.toLowerCase().contains(textoBusca);
            final telDigitos = c.telefone.replaceAll(RegExp(r'[^0-9]'), '');
            final matchTel = c.telefone.toLowerCase().contains(textoBusca) ||
                (buscaDigitos.isNotEmpty && telDigitos.contains(buscaDigitos));
            return matchNome || matchTel;
          }).toList();

    final temFiltroRetencao = _filtroRetencao != 'todos_risco';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 🔍 BUSCA + BOTÃO DE FILTROS DA RETENÇÃO
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _buscaController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Buscar cliente em retorno...',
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
                  onPressed: _abrirModalFiltrosRetencao,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.tune, size: 18),
                      const SizedBox(width: 6),
                      const Text('Filtros', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      if (temFiltroRetencao) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.22),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            '1',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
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

        if (temFiltroRetencao)
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _buildChipFiltroAtivo(_rotuloFiltroRetencao(), () {
                  setState(() => _filtroRetencao = 'todos_risco');
                }),
              ],
            ),
          ),

        if (listaFinal.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              '⚠️ ${listaFinal.length} cliente(s) aguardando contato',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Colors.orange.shade900),
            ),
          ),

        Expanded(
          child: listaFinal.isEmpty
              ? const Center(
                  child: Text(
                    'Nenhuma cliente em risco encontrada! Parabéns!',
                    style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: listaFinal.length,
                  itemBuilder: (context, index) => _buildCartaoRetencao(listaFinal[index], hojeZerado),
                ),
        ),
      ],
    );
  }

  Widget _buildCartaoRetencao(Cliente cliente, DateTime hojeZerado) {
    final dias = _diasDesdeUltimaRef(cliente, hojeZerado);

    Color corAlerta = Colors.orange.shade800;
    String nivel = 'ATENÇÃO';
    if (dias > 31) {
      corAlerta = Colors.red.shade700;
      nivel = 'CRÍTICO';
    }

    final ultimosServicos = _ultimosServicosPorCliente[cliente.id];

    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: corAlerta.withOpacity(0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    cliente.nome,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1F2A22)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: corAlerta.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '⏳ $dias dias ($nivel)',
                    style: TextStyle(color: corAlerta, fontWeight: FontWeight.bold, fontSize: 10.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _formatarTelefone(cliente.telefone),
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 8),

            if (_carregandoMetricas)
              const Text('Carregando últimos procedimentos...', style: TextStyle(fontSize: 12, color: Colors.grey))
            else if (ultimosServicos != null && ultimosServicos.isNotEmpty)
              RichText(
                text: TextSpan(
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
                  children: [
                    const TextSpan(text: '💅 Últimos procedimentos: ', style: TextStyle(fontWeight: FontWeight.bold)),
                    TextSpan(text: ultimosServicos),
                  ],
                ),
              )
            else
              const Text('Nenhum procedimento concluído registrado.', style: TextStyle(fontSize: 12, color: Colors.grey)),

            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.green.shade600,
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.wechat, size: 17),
                    label: const Text('WhatsApp', style: TextStyle(fontWeight: FontWeight.bold)),
                    onPressed: () {
                      showModalBottomSheet(
                        context: context,
                        backgroundColor: Colors.white,
                        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                        builder: (ctx) => SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('Escolha a abordagem para enviar:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                const SizedBox(height: 16),
                                ListTile(
                                  leading: const CircleAvatar(backgroundColor: Colors.pinkAccent, child: Icon(Icons.favorite, color: Colors.white, size: 20)),
                                  title: const Text('Opção 1: Saudade (Padrão)', style: TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: const Text('Diga que sentiu a falta dela no Studio.'),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    WhatsAppService.enviarRetencao(telefone: cliente.telefone, nomeCliente: cliente.nome, diasAusente: dias, variante: 1);
                                  },
                                ),
                                const Divider(height: 1),
                                ListTile(
                                  leading: const CircleAvatar(backgroundColor: Colors.orange, child: Icon(Icons.card_giftcard, color: Colors.white, size: 20)),
                                  title: const Text('Opção 2: Novidades / Mimo', style: TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: const Text('Atraia com uma promoção ou novidade.'),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    WhatsAppService.enviarRetencao(telefone: cliente.telefone, nomeCliente: cliente.nome, diasAusente: dias, variante: 2);
                                  },
                                ),
                                const Divider(height: 1),
                                ListTile(
                                  leading: const CircleAvatar(backgroundColor: Colors.blue, child: Icon(Icons.help_outline, color: Colors.white, size: 20)),
                                  title: const Text('Opção 3: Feedback', style: TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: const Text('Pergunte carinhosamente o motivo da ausência.'),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    WhatsAppService.enviarRetencao(telefone: cliente.telefone, nomeCliente: cliente.nome, diasAusente: dias, variante: 3);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _primaryColor,
                      side: const BorderSide(color: _borderAccent),
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.history, size: 16),
                    label: const Text('Histórico', style: TextStyle(fontWeight: FontWeight.bold)),
                    onPressed: () => context.push('${AppRoutes.clienteHistorico}/${cliente.id}'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
