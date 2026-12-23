import 'dart:js_interop';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/storage/whatsapp_service.dart';
import '../../agenda/controllers/agendamento_controller.dart';
import '../../agenda/models/agendamento.dart';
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

class _ControleRetencaoItem {
  const _ControleRetencaoItem({this.ultimaChamada, this.pausada = false});
  final DateTime? ultimaChamada;
  final bool pausada;
}

class _MetricasClientesCalculadas {
  const _MetricasClientesCalculadas({
    required this.clientesComAgendamentoPendente,
    required this.visitasSempre,
    required this.gastosSempre,
    required this.visitasAnoAtual,
    required this.gastosAnoAtual,
    required this.visitas6Meses,
    required this.gastos6Meses,
    required this.ultimaVisitaPorCliente,
    required this.ultimosServicosPorCliente,
  });

  final Set<String> clientesComAgendamentoPendente;
  final Map<String, int> visitasSempre;
  final Map<String, double> gastosSempre;
  final Map<String, int> visitasAnoAtual;
  final Map<String, double> gastosAnoAtual;
  final Map<String, int> visitas6Meses;
  final Map<String, double> gastos6Meses;
  final Map<String, DateTime> ultimaVisitaPorCliente;
  final Map<String, String> ultimosServicosPorCliente;
}

class ClientesScreen extends ConsumerStatefulWidget {
  const ClientesScreen({super.key});

  @override
  ConsumerState<ClientesScreen> createState() => _ClientesScreenState();
}

class _ClientesScreenState extends ConsumerState<ClientesScreen> with SingleTickerProviderStateMixin {
  static const Color _primaryColor = Color(0xFF3A4E40);
  static const Color _lightAccent = Color(0xFFE8EFEA);
  static const Color _borderAccent = Color(0xFFB5C4B9);

  late TabController _tabController;
  final TextEditingController _buscaController = TextEditingController();

  String _filtroTop = 'faturamento';
  String _filtroTempoTop = 'sempre';
  String _filtroTodos = 'todos';
  String _ordenacaoTodos = 'nome';
  String _filtroRetencao = 'todos_risco';
  String _ordenacaoRetencao = 'quentes_vip';
  String _subAbaRetencao = 'falta_chamar';

  Map<String, _ControleRetencaoItem> _controleRetencao = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _carregarControleRetencao();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _buscaController.dispose();
    super.dispose();
  }

  // 🎯 CALCULA TUDO EM MEMÓRIA (ZERO LEITURAS EXTRAS DE AGENDAMENTOS NO FIREBASE)
  _MetricasClientesCalculadas _calcularMetricasEmMemoria(List<Agendamento> agendamentos, DateTime hoje) {
    final hojeZerado = DateTime(hoje.year, hoje.month, hoje.day);
    final Set<String> setPendentes = {};
    final Map<String, int> vSempre = {};
    final Map<String, double> gSempre = {};
    final Map<String, int> vAnoAtual = {};
    final Map<String, double> gAnoAtual = {};
    final Map<String, int> v6Meses = {};
    final Map<String, double> g6Meses = {};
    final Map<String, DateTime> ultimasVisitas = {};
    final Map<String, _ListaServicosHistorico> servicosConcluidos = {};

    for (final a in agendamentos) {
      if (a.clienteId == 'BLOQUEIO' || a.status == AgendamentoStatus.cancelado) continue;

      final cId = a.clienteId;
      final dataAg = a.data;
      final val = a.valor;

      if (a.status == AgendamentoStatus.confirmado ||
          (a.status == AgendamentoStatus.agendado && !dataAg.isBefore(hojeZerado))) {
        setPendentes.add(cId);
      }

      if (a.status == AgendamentoStatus.confirmado || a.status == AgendamentoStatus.concluido) {
        vSempre[cId] = (vSempre[cId] ?? 0) + 1;
        gSempre[cId] = (gSempre[cId] ?? 0.0) + val;

        final atualMaisRecente = ultimasVisitas[cId];
        if (atualMaisRecente == null || dataAg.isAfter(atualMaisRecente)) {
          ultimasVisitas[cId] = dataAg;
        }

        if (a.status == AgendamentoStatus.concluido) {
          final servicoNome = a.servico.trim();
          if (servicoNome.isNotEmpty) {
            servicosConcluidos.putIfAbsent(cId, () => []).add(
              _ServicoHistoricoItem(data: dataAg, servico: servicoNome),
            );
          }
        }

        if (dataAg.year == hoje.year) {
          vAnoAtual[cId] = (vAnoAtual[cId] ?? 0) + 1;
          gAnoAtual[cId] = (gAnoAtual[cId] ?? 0.0) + val;
        }

        final diffMeses = (hoje.year - dataAg.year) * 12 + hoje.month - dataAg.month;
        if (diffMeses <= 6 && diffMeses >= 0) {
          v6Meses[cId] = (v6Meses[cId] ?? 0) + 1;
          g6Meses[cId] = (g6Meses[cId] ?? 0.0) + val;
        }
      }
    }

    final Map<String, String> resumoUltimosServicos = {};
    servicosConcluidos.forEach((cId, itens) {
      itens.sort((a, b) => b.data.compareTo(a.data));
      final recentes = itens.take(3).map((e) => e.servico).toList();
      if (recentes.isEmpty) return;

      final primeiro = recentes.first;
      int repeticoes = 1;
      for (int i = 1; i < recentes.length; i++) {
        if (recentes[i].toLowerCase() == primeiro.toLowerCase()) {
          repeticoes++;
        } else {
          break;
        }
      }

      if (repeticoes > 1) {
        resumoUltimosServicos[cId] = '$primeiro (${repeticoes}x)';
      } else {
        final List<String> distintos = [];
        for (final nome in recentes) {
          if (!distintos.any((d) => d.toLowerCase() == nome.toLowerCase())) {
            distintos.add(nome);
          }
          if (distintos.length == 2) break;
        }
        resumoUltimosServicos[cId] = distintos.join(' • ');
      }
    });

    return _MetricasClientesCalculadas(
      clientesComAgendamentoPendente: setPendentes,
      visitasSempre: vSempre,
      gastosSempre: gSempre,
      visitasAnoAtual: vAnoAtual,
      gastosAnoAtual: gAnoAtual,
      visitas6Meses: v6Meses,
      gastos6Meses: g6Meses,
      ultimaVisitaPorCliente: ultimasVisitas,
      ultimosServicosPorCliente: resumoUltimosServicos,
    );
  }

  Future<void> _carregarControleRetencao() async {
    try {
      final snap = await FirebaseFirestore.instance.collection('clientes').get();
      final Map<String, _ControleRetencaoItem> mapa = {};
      for (final doc in snap.docs) {
        final data = doc.data();
        final bool pausada = data['retencaoPausada'] == true;
        DateTime? ultimaChamada;
        final rawChamada = data['retencaoUltimaChamada'];
        if (rawChamada is Timestamp) {
          ultimaChamada = rawChamada.toDate();
        } else if (rawChamada is String) {
          ultimaChamada = DateTime.tryParse(rawChamada);
        }
        if (pausada || ultimaChamada != null) {
          mapa[doc.id] = _ControleRetencaoItem(ultimaChamada: ultimaChamada, pausada: pausada);
        }
      }
      if (mounted) setState(() => _controleRetencao = mapa);
    } catch (e) {
      debugPrint('Erro ao carregar controle de retenção: $e');
    }
  }

  Future<void> _marcarComoChamada(Cliente cliente, {bool mostrarAviso = true}) async {
    final agora = DateTime.now();
    final anterior = _controleRetencao[cliente.id];
    setState(() {
      _controleRetencao[cliente.id] = _ControleRetencaoItem(ultimaChamada: agora, pausada: false);
    });
    try {
      await FirebaseFirestore.instance.collection('clientes').doc(cliente.id).set({
        'retencaoUltimaChamada': agora.toIso8601String(),
        'retencaoPausada': false,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Erro ao salvar marcação de chamada: $e');
    }
    if (mostrarAviso && mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${cliente.nome} marcada como chamada hoje ✓'),
          backgroundColor: _primaryColor,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Desfazer',
            textColor: Colors.white,
            onPressed: () => _restaurarControleRetencao(cliente.id, anterior),
          ),
        ),
      );
    }
  }

  Future<void> _limparChamada(Cliente cliente) async {
    final atual = _controleRetencao[cliente.id];
    setState(() {
      if (atual != null && atual.pausada) {
        _controleRetencao[cliente.id] = const _ControleRetencaoItem(ultimaChamada: null, pausada: true);
      } else {
        _controleRetencao.remove(cliente.id);
      }
    });
    try {
      await FirebaseFirestore.instance.collection('clientes').doc(cliente.id).set({
        'retencaoUltimaChamada': FieldValue.delete(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Erro ao limpar marcação de chamada: $e');
    }
    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${cliente.nome} voltou para "Falta chamar".'),
          backgroundColor: _primaryColor,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _alterarPausaRetencao(Cliente cliente, bool pausar) async {
    final anterior = _controleRetencao[cliente.id];
    setState(() {
      if (pausar) {
        _controleRetencao[cliente.id] = _ControleRetencaoItem(ultimaChamada: anterior?.ultimaChamada, pausada: true);
      } else if (anterior?.ultimaChamada != null) {
        _controleRetencao[cliente.id] = _ControleRetencaoItem(ultimaChamada: anterior?.ultimaChamada, pausada: false);
      } else {
        _controleRetencao.remove(cliente.id);
      }
    });
    try {
      await FirebaseFirestore.instance.collection('clientes').doc(cliente.id).set({
        'retencaoPausada': pausar,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Erro ao atualizar pausa de retenção: $e');
    }
    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(pausar ? '${cliente.nome} pausada da retenção.' : '${cliente.nome} reativada na retenção.'),
          backgroundColor: _primaryColor,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Desfazer',
            textColor: Colors.white,
            onPressed: () => _restaurarControleRetencao(cliente.id, anterior),
          ),
        ),
      );
    }
  }

  Future<void> _restaurarControleRetencao(String clienteId, _ControleRetencaoItem? anterior) async {
    setState(() {
      if (anterior == null) {
        _controleRetencao.remove(clienteId);
      } else {
        _controleRetencao[clienteId] = anterior;
      }
    });
    try {
      await FirebaseFirestore.instance.collection('clientes').doc(clienteId).set({
        'retencaoUltimaChamada': anterior?.ultimaChamada != null ? anterior!.ultimaChamada!.toIso8601String() : FieldValue.delete(),
        'retencaoPausada': anterior?.pausada ?? false,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Erro ao desfazer controle de retenção: $e');
    }
  }

  bool _estaPausada(String clienteId) => _controleRetencao[clienteId]?.pausada == true;

  int? _diasDesdeUltimaChamada(String clienteId, DateTime hojeZerado) {
    final dataChamada = _controleRetencao[clienteId]?.ultimaChamada;
    if (dataChamada == null) return null;
    final chamadaZerada = DateTime(dataChamada.year, dataChamada.month, dataChamada.day);
    final diff = hojeZerado.difference(chamadaZerada).inDays;
    return diff < 0 ? 0 : diff;
  }

  bool _foiChamadaRecentemente(String clienteId, DateTime hojeZerado) {
    if (_estaPausada(clienteId)) return false;
    final dias = _diasDesdeUltimaChamada(clienteId, hojeZerado);
    return dias != null && dias < 15;
  }

  String _rotuloChamadaRecente(int diasChamada) {
    if (diasChamada == 0) return '✓ Chamada hoje';
    if (diasChamada == 1) return '✓ Chamada ontem';
    return '✓ Chamada há ${diasChamada}d';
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

  // Exibe primeiro nome + sobrenome de forma limpa no Pódio (ex: "Sofia Vitória")
  String _nomeParaPodio(String nome) {
    final partes = nome.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (partes.length <= 2) return nome.trim();
    return '${partes[0]} ${partes[1]}';
  }

  DateTime? _obterUltimaVisita(Cliente c, _MetricasClientesCalculadas metricas) {
    final calc = metricas.ultimaVisitaPorCliente[c.id];
    if (calc != null && c.ultimaVisita != null) {
      return calc.isAfter(c.ultimaVisita!) ? calc : c.ultimaVisita;
    }
    return calc ?? c.ultimaVisita;
  }

  int _obterVisitasTotais(Cliente c, _MetricasClientesCalculadas metricas) {
    final vCalc = metricas.visitasSempre[c.id] ?? 0;
    return vCalc > c.totalVisitas ? vCalc : c.totalVisitas;
  }

  double _obterTicketMedio(Cliente c, Map<String, int> mapaVisitas, Map<String, double> mapaGastos) {
    final visitas = mapaVisitas[c.id] ?? 0;
    final gasto = mapaGastos[c.id] ?? 0.0;
    return (visitas > 0 && gasto > 0) ? (gasto / visitas) : 0.0;
  }

  int _diasDesdeUltimaRef(Cliente c, DateTime hojeZerado, _MetricasClientesCalculadas metricas) {
    final dataRef = _obterUltimaVisita(c, metricas) ?? c.createdAt;
    final refZerada = DateTime(dataRef.year, dataRef.month, dataRef.day);
    return hojeZerado.difference(refZerada).inDays;
  }

  String _statusCliente(Cliente c, DateTime hojeZerado, Set<String> idsVip, _MetricasClientesCalculadas metricas) {
    final dias = _diasDesdeUltimaRef(c, hojeZerado, metricas);
    final visitas = _obterVisitasTotais(c, metricas);
    final pendente = metricas.clientesComAgendamentoPendente.contains(c.id);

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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cliente sem telefone cadastrado.')));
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Telefone copiado para a área de transferência!')));
    }
  }

  int _contarFiltrosAtivosTodos() {
    int total = 0;
    if (_filtroTodos != 'todos') total++;
    if (_ordenacaoTodos != 'nome') total++;
    return total;
  }

  int _contarFiltrosAtivosRetencao() {
    int total = 0;
    if (_filtroRetencao != 'todos_risco') total++;
    if (_ordenacaoRetencao != 'quentes_vip') total++;
    return total;
  }

  String _rotuloFiltroTodos() {
    switch (_filtroTodos) {
      case 'recentes': return 'Recentes (7d)';
      case 'ativas': return 'Ativas';
      case 'vip': return '★ VIP';
      case 'retorno': return 'Retorno / Inativas';
      case 'aniversarios': return 'Aniversários do mês';
      default: return 'Todas';
    }
  }

  String _rotuloOrdenacaoTodos() {
    if (_ordenacaoTodos == 'ultima_visita') return 'Última visita';
    if (_ordenacaoTodos == 'mais_visitas') return 'Mais visitas';
    return 'Nome (A-Z)';
  }

  String _rotuloFiltroRetencao() {
    if (_filtroRetencao == 'quentes') return '🔥 Quentes (20–35d)';
    if (_filtroRetencao == '20') return '20 a 29 dias';
    if (_filtroRetencao == '30') return '30 a 31 dias';
    if (_filtroRetencao == '31_mais') return '+ de 31 dias';
    return 'Risco Geral';
  }

  String _rotuloOrdenacaoRetencao() {
    if (_ordenacaoRetencao == 'maior_ticket') return 'Ordem: Maior Ticket';
    if (_ordenacaoRetencao == 'mais_antigas') return 'Ordem: Mais Antigas';
    return 'Ordem: Quentes + VIP';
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
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _primaryColor)),
          const SizedBox(width: 6),
          InkWell(onTap: onRemove, child: const Icon(Icons.close, size: 15, color: _primaryColor)),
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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(left: 20, right: 20, top: 12, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Filtrar Clientes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _primaryColor)),
                        IconButton(icon: const Icon(Icons.close, color: Colors.black54), onPressed: () => Navigator.pop(modalContext)),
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
                        final isSelected = tempPerfil == id;
                        return ChoiceChip(
                          label: Text(op['label']!, style: TextStyle(color: isSelected ? Colors.white : Colors.black87, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, fontSize: 12)),
                          selected: isSelected,
                          showCheckmark: false,
                          selectedColor: _primaryColor,
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: isSelected ? _primaryColor : _borderAccent)),
                          onSelected: (selected) { if (selected) setModalState(() => tempPerfil = id); },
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
                        final isSelected = tempOrdem == id;
                        return ChoiceChip(
                          label: Text(op['label']!, style: TextStyle(color: isSelected ? Colors.white : Colors.black87, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, fontSize: 12)),
                          selected: isSelected,
                          showCheckmark: false,
                          selectedColor: _primaryColor,
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: isSelected ? _primaryColor : _borderAccent)),
                          onSelected: (selected) { if (selected) setModalState(() => tempOrdem = id); },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(foregroundColor: _primaryColor, side: const BorderSide(color: _primaryColor), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                            onPressed: () {
                              setModalState(() { tempPerfil = 'todos'; tempOrdem = 'nome'; });
                              setState(() { _filtroTodos = 'todos'; _ordenacaoTodos = 'nome'; });
                            },
                            child: const Text('Limpar', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: _primaryColor, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                            onPressed: () {
                              setState(() { _filtroTodos = tempPerfil; _ordenacaoTodos = tempOrdem; });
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
    String tempOrdem = _ordenacaoRetencao;
    final opcoesTempo = [
      {'id': 'todos_risco', 'label': 'Risco Geral (20+ dias)'},
      {'id': 'quentes', 'label': '🔥 Quentes (20 a 35d)'},
      {'id': '20', 'label': '🟡 20 a 29 Dias'},
      {'id': '30', 'label': '🟠 30 a 31 Dias'},
      {'id': '31_mais', 'label': '🔴 + de 31 Dias'},
    ];
    final opcoesOrdem = [
      {'id': 'quentes_vip', 'label': 'Quentes + VIP'},
      {'id': 'maior_ticket', 'label': 'Maior Ticket (R\$)'},
      {'id': 'mais_antigas', 'label': 'Mais Antigas'},
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(left: 20, right: 20, top: 12, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Filtrar Retenção', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _primaryColor)),
                        IconButton(icon: const Icon(Icons.close, color: Colors.black54), onPressed: () => Navigator.pop(modalContext)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text('Tempo sem visitar', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: opcoesTempo.map((op) {
                        final id = op['id']!;
                        final isSelected = tempRetencao == id;
                        return ChoiceChip(
                          label: Text(op['label']!, style: TextStyle(color: isSelected ? Colors.white : Colors.black87, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, fontSize: 12)),
                          selected: isSelected,
                          showCheckmark: false,
                          selectedColor: _primaryColor,
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: isSelected ? _primaryColor : _borderAccent)),
                          onSelected: (selected) { if (selected) setModalState(() => tempRetencao = id); },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    const Text('Priorizar por', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: opcoesOrdem.map((op) {
                        final id = op['id']!;
                        final isSelected = tempOrdem == id;
                        return ChoiceChip(
                          label: Text(op['label']!, style: TextStyle(color: isSelected ? Colors.white : Colors.black87, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, fontSize: 12)),
                          selected: isSelected,
                          showCheckmark: false,
                          selectedColor: _primaryColor,
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: isSelected ? _primaryColor : _borderAccent)),
                          onSelected: (selected) { if (selected) setModalState(() => tempOrdem = id); },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(foregroundColor: _primaryColor, side: const BorderSide(color: _primaryColor), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                            onPressed: () {
                              setModalState(() { tempRetencao = 'todos_risco'; tempOrdem = 'quentes_vip'; });
                              setState(() { _filtroRetencao = 'todos_risco'; _ordenacaoRetencao = 'quentes_vip'; });
                            },
                            child: const Text('Limpar', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: _primaryColor, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                            onPressed: () {
                              setState(() { _filtroRetencao = tempRetencao; _ordenacaoRetencao = tempOrdem; });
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
            border: Border.all(color: selecionado ? _primaryColor : corBorda, width: selecionado ? 1.8 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icone, size: 18, color: corIcone),
              const SizedBox(height: 6),
              Text(titulo, style: TextStyle(fontSize: 10.5, color: Colors.grey.shade700, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(valor, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: corTextoValor))),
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
          onTap: () { _tabController.animateTo(index); setState(() {}); },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: selecionado ? _primaryColor : Colors.transparent, borderRadius: BorderRadius.circular(20)),
            child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, fontWeight: selecionado ? FontWeight.bold : FontWeight.w600, color: selecionado ? Colors.white : _primaryColor), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: _lightAccent, borderRadius: BorderRadius.circular(24), border: Border.all(color: _borderAccent.withOpacity(0.7))),
      child: Row(children: [tabItem(0, 'Todos'), tabItem(1, '🎯 Retenção'), tabItem(2, '🏆 Top Clientes')]),
    );
  }

  Widget _buildSubFiltroChipRetencao({required String id, required String label, required bool mostrarPonto}) {
    final selecionado = _subAbaRetencao == id;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => setState(() => _subAbaRetencao = id),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(color: selecionado ? _primaryColor : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: selecionado ? _primaryColor : _borderAccent)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (mostrarPonto && selecionado) ...[
                Container(width: 6, height: 6, decoration: const BoxDecoration(color: Color(0xFFA7D3B4), shape: BoxShape.circle)),
                const SizedBox(width: 5),
              ],
              Flexible(child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: selecionado ? FontWeight.bold : FontWeight.w600, color: selecionado ? Colors.white : _primaryColor), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final clientesAsync = ref.watch(clienteControllerProvider);
    final agendamentosAsync = ref.watch(todosAgendamentosProvider);
    final todosAgendamentos = agendamentosAsync.value ?? [];
    final carregandoMetricas = agendamentosAsync.isLoading && todosAgendamentos.isEmpty;
    final moeda = NumberFormat.simpleCurrency(locale: 'pt_BR');

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAF9),
      appBar: AppBar(
        toolbarHeight: 54,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: const Color(0xFFF9FAF9),
        titleSpacing: 16,
        title: const Text('Clientes', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: _primaryColor)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _primaryColor, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0), minimumSize: const Size(0, 36), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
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
          final metricas = _calcularMetricasEmMemoria(todosAgendamentos, hoje);

          final Map<String, int> mapaVisitasSempreFinal = {};
          final Map<String, double> mapaGastosSempreFinal = {};
          for (final c in todosClientes) {
            final vCalc = metricas.visitasSempre[c.id] ?? 0;
            final gCalc = metricas.gastosSempre[c.id] ?? 0.0;
            mapaVisitasSempreFinal[c.id] = vCalc > c.totalVisitas ? vCalc : c.totalVisitas;
            mapaGastosSempreFinal[c.id] = gCalc > c.totalGasto ? gCalc : c.totalGasto;
          }

          final mapaVisitasAtivo = _filtroTempoTop == 'ano_atual'
              ? metricas.visitasAnoAtual
              : (_filtroTempoTop == '6_meses' ? metricas.visitas6Meses : mapaVisitasSempreFinal);
          final mapaGastosAtivo = _filtroTempoTop == 'ano_atual'
              ? metricas.gastosAnoAtual
              : (_filtroTempoTop == '6_meses' ? metricas.gastos6Meses : mapaGastosSempreFinal);

          final rankingVip = List<Cliente>.from(todosClientes.where((c) => (mapaVisitasSempreFinal[c.id] ?? 0) >= 3));
          rankingVip.sort((a, b) => (mapaGastosSempreFinal[b.id] ?? 0.0).compareTo(mapaGastosSempreFinal[a.id] ?? 0.0));
          final Set<String> idsVip = rankingVip.take(10).map((c) => c.id).toSet();

          final topClientes = List<Cliente>.from(todosClientes.where((c) => (mapaVisitasAtivo[c.id] ?? 0) > 0));
          if (_filtroTop == 'faturamento') {
            topClientes.sort((a, b) => (mapaGastosAtivo[b.id] ?? 0.0).compareTo(mapaGastosAtivo[a.id] ?? 0.0));
          } else {
            topClientes.sort((a, b) => (mapaVisitasAtivo[b.id] ?? 0).compareTo(mapaVisitasAtivo[a.id] ?? 0));
          }

          final List<Cliente> clientesEmRisco = [];
          for (final c in todosClientes) {
            final dias = _diasDesdeUltimaRef(c, hojeZerado, metricas);
            if (dias >= 20 && !metricas.clientesComAgendamentoPendente.contains(c.id)) {
              clientesEmRisco.add(c);
            }
          }

          final totalFaltaChamar = clientesEmRisco.where((c) => !_estaPausada(c.id) && !_foiChamadaRecentemente(c.id, hojeZerado)).length;
          final totalAniversariantesMes = todosClientes.where((c) => c.aniversario != null && c.aniversario!.month == hoje.month).length;

          return Column(
            children: [
              const SizedBox(height: 2),
              _buildSegmentedTabs(),
              const SizedBox(height: 10),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _construirAbaTodos(todosClientes, moeda, hojeZerado, idsVip, totalFaltaChamar, totalAniversariantesMes, metricas, carregandoMetricas),
                    _construirAbaRetencao(clientesEmRisco, moeda, hojeZerado, idsVip, mapaVisitasSempreFinal, mapaGastosSempreFinal, metricas, carregandoMetricas),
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

  Widget _construirAbaTodos(
    List<Cliente> listaBase,
    NumberFormat moeda,
    DateTime hojeZerado,
    Set<String> idsVip,
    int totalFaltaChamar,
    int totalAniversariantesMes,
    _MetricasClientesCalculadas metricas,
    bool carregandoMetricas,
  ) {
    final hoje = DateTime.now();
    final filtradosPorPerfil = listaBase.where((c) {
      if (_filtroTodos == 'recentes') return hoje.difference(c.createdAt).inDays <= 7;
      if (_filtroTodos == 'aniversarios') return c.aniversario != null && c.aniversario!.month == hoje.month;
      if (_filtroTodos == 'vip') return idsVip.contains(c.id);
      if (_filtroTodos == 'ativas') {
        final st = _statusCliente(c, hojeZerado, idsVip, metricas);
        return st == 'Ativa' || st == 'VIP' || st == 'Nova';
      }
      if (_filtroTodos == 'retorno') {
        final st = _statusCliente(c, hojeZerado, idsVip, metricas);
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
            return matchNome || c.telefone.toLowerCase().contains(textoBusca) || (buscaDigitos.isNotEmpty && telDigitos.contains(buscaDigitos));
          }).toList();

    if (_ordenacaoTodos == 'ultima_visita') {
      listaFinal.sort((a, b) => (_obterUltimaVisita(b, metricas) ?? DateTime(1990)).compareTo(_obterUltimaVisita(a, metricas) ?? DateTime(1990)));
    } else if (_ordenacaoTodos == 'mais_visitas') {
      listaFinal.sort((a, b) => _obterVisitasTotais(b, metricas).compareTo(_obterVisitasTotais(a, metricas)));
    } else {
      listaFinal.sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
    }

    final filtrosAtivos = _contarFiltrosAtivosTodos();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildMiniKpiCard(icone: Icons.people_outline, corIcone: _primaryColor, titulo: 'Total', valor: '${listaBase.length} clientes', corFundo: Colors.white, corBorda: _borderAccent, corTextoValor: const Color(0xFF1F2A22), selecionado: _filtroTodos == 'todos', onTap: () => setState(() => _filtroTodos = 'todos')),
                const SizedBox(width: 8),
                _buildMiniKpiCard(icone: Icons.timer_outlined, corIcone: Colors.orange.shade800, titulo: 'Retorno +20d', valor: '$totalFaltaChamar chamar', corFundo: Colors.orange.shade50, corBorda: Colors.orange.shade200, corTextoValor: Colors.orange.shade900, selecionado: false, onTap: () { _tabController.animateTo(1); setState(() => _subAbaRetencao = 'falta_chamar'); }),
                const SizedBox(width: 8),
                _buildMiniKpiCard(icone: Icons.cake_outlined, corIcone: _primaryColor, titulo: 'Aniversários', valor: '$totalAniversariantesMes no mês', corFundo: _lightAccent, corBorda: _borderAccent, corTextoValor: _primaryColor, selecionado: _filtroTodos == 'aniversarios', onTap: () => setState(() => _filtroTodos = 'aniversarios')),
              ],
            ),
          ),
        ),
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
                    suffixIcon: textoBusca.isNotEmpty ? IconButton(icon: const Icon(Icons.clear, size: 18, color: Colors.grey), onPressed: () { _buscaController.clear(); setState(() {}); }) : null,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _borderAccent)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _borderAccent)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _primaryColor, width: 1.5)),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _primaryColor, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  onPressed: _abrirModalFiltrosTodos,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.tune, size: 18),
                      const SizedBox(width: 6),
                      const Text('Filtros', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      if (filtrosAtivos > 0) ...[
                        const SizedBox(width: 6),
                        Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: Colors.white.withOpacity(0.22), borderRadius: BorderRadius.circular(10)), child: Text('$filtrosAtivos', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white))),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (filtrosAtivos > 0)
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                if (_filtroTodos != 'todos') _buildChipFiltroAtivo(_rotuloFiltroTodos(), () => setState(() => _filtroTodos = 'todos')),
                if (_ordenacaoTodos != 'nome') _buildChipFiltroAtivo(_rotuloOrdenacaoTodos(), () => setState(() => _ordenacaoTodos = 'nome')),
              ],
            ),
          ),
        Expanded(
          child: listaFinal.isEmpty
              ? const Center(child: Text('Nenhuma cliente encontrada.', style: TextStyle(color: Colors.grey)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  itemCount: listaFinal.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final cliente = listaFinal[index];
                    final status = _statusCliente(cliente, hojeZerado, idsVip, metricas);
                    final visitas = _obterVisitasTotais(cliente, metricas);
                    final ultimaVisita = _obterUltimaVisita(cliente, metricas);
                    final dataFmt = ultimaVisita != null ? DateFormat('dd/MM/yyyy').format(ultimaVisita) : (carregandoMetricas ? 'Carregando...' : 'Sem visitas');
                    final ehAniversarianteMes = cliente.aniversario != null && cliente.aniversario!.month == hoje.month;

                    Color badgeBg = Colors.green.shade50;
                    Color badgeTxt = Colors.green.shade800;
                    Color dotColor = Colors.green.shade600;
                    String badgeLabel = 'Ativa';
                    if (status == 'VIP') {
                      badgeBg = Colors.amber.shade100; badgeTxt = Colors.amber.shade900; dotColor = Colors.amber.shade700; badgeLabel = '★ VIP';
                    } else if (status == 'Retorno') {
                      badgeBg = Colors.orange.shade100; badgeTxt = Colors.orange.shade900; dotColor = Colors.orange.shade700; badgeLabel = 'Retorno';
                    } else if (status == 'Inativa') {
                      badgeBg = Colors.grey.shade200; badgeTxt = Colors.grey.shade800; dotColor = Colors.red.shade400; badgeLabel = 'Inativa';
                    } else if (status == 'Nova') {
                      badgeBg = _lightAccent; badgeTxt = _primaryColor; dotColor = _primaryColor; badgeLabel = 'Nova';
                    }

                    return Card(
                      margin: EdgeInsets.zero,
                      elevation: 0,
                      color: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: _borderAccent)),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => context.push('${AppRoutes.clienteHistorico}/${cliente.id}'),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 11, 10, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Linha 1: Avatar + Nome completo (com sobrenome!) + Menu ⋮ compacto
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      CircleAvatar(radius: 19, backgroundColor: _lightAccent, child: Text(_obterIniciais(cliente.nome), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: _primaryColor))),
                                      Positioned(right: -1, bottom: -1, child: Container(width: 13, height: 13, decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.8)), child: status == 'VIP' ? const Icon(Icons.star, size: 8, color: Colors.white) : null)),
                                    ],
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          cliente.nome,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1F2A22), height: 1.2),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              _formatarTelefone(cliente.telefone),
                                              style: TextStyle(fontSize: 12, color: Colors.grey.shade700, fontWeight: FontWeight.w500),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(6)),
                                              child: Text(badgeLabel, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: badgeTxt)),
                                            ),
                                            if (ehAniversarianteMes) const Text('🎂', style: TextStyle(fontSize: 12)),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: PopupMenuButton<String>(
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(minWidth: 150),
                                      icon: Icon(Icons.more_vert, size: 19, color: Colors.grey.shade600),
                                      onSelected: (acao) {
                                        if (acao == 'editar') context.push('${AppRoutes.clienteEditar}/${cliente.id}');
                                        if (acao == 'historico') context.push('${AppRoutes.clienteHistorico}/${cliente.id}');
                                        if (acao == 'whatsapp') _abrirWhatsAppDireto(cliente);
                                      },
                                      itemBuilder: (ctx) => const [
                                        PopupMenuItem(value: 'editar', child: Row(children: [Icon(Icons.edit_outlined, size: 18, color: _primaryColor), SizedBox(width: 8), Text('Editar cadastro')])),
                                        PopupMenuItem(value: 'historico', child: Row(children: [Icon(Icons.history, size: 18, color: _primaryColor), SizedBox(width: 8), Text('Ver histórico')])),
                                        PopupMenuItem(value: 'whatsapp', child: Row(children: [Icon(Icons.wechat, size: 18, color: Colors.green), SizedBox(width: 8), Text('Chamar no WhatsApp')])),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              // Linha 2: Visitas + Última visita sem corte | WhatsApp + Histórico
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      visitas > 0
                                          ? '$visitas ${visitas == 1 ? 'visita' : 'visitas'} • Última: $dataFmt'
                                          : 'Última: $dataFmt',
                                      style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () => _abrirWhatsAppDireto(cliente),
                                    child: Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(color: Colors.green.shade600, shape: BoxShape.circle),
                                      child: const Icon(Icons.wechat, color: Colors.white, size: 17),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () => context.push('${AppRoutes.clienteHistorico}/${cliente.id}'),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(color: _lightAccent, borderRadius: BorderRadius.circular(10), border: Border.all(color: _borderAccent)),
                                      child: const Text('Histórico', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: _primaryColor)),
                                    ),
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

  // 🏆 OPÇÃO 1: PÓDIO VISUAL + CONCENTRAÇÃO VIP (100% LEVE EM MEMÓRIA)
  Widget _buildColunaPodio({
    required Cliente cliente,
    required int posicao,
    required double alturaPedestal,
    required String valorPrincipal,
    required String subtitulo,
    required Color corDestaque,
    required String medalha,
  }) {
    final ehPrimeiro = posicao == 1;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('${AppRoutes.clienteHistorico}/${cliente.id}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(medalha, style: TextStyle(fontSize: ehPrimeiro ? 26 : 22)),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: corDestaque, width: ehPrimeiro ? 2.5 : 2),
                ),
                child: CircleAvatar(
                  radius: ehPrimeiro ? 20 : 17,
                  backgroundColor: Colors.white,
                  child: Text(
                    _obterIniciais(cliente.nome),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: ehPrimeiro ? 13 : 11.5,
                      color: _primaryColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _nomeParaPodio(cliente.nome),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: ehPrimeiro ? 12.5 : 11.5,
                  color: const Color(0xFF1F2A22),
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  valorPrincipal,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: ehPrimeiro ? 13.5 : 12,
                    color: _primaryColor,
                  ),
                ),
              ),
              Text(
                subtitulo,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                height: alturaPedestal,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      ehPrimeiro ? _primaryColor.withOpacity(0.22) : _primaryColor.withOpacity(0.12),
                      ehPrimeiro ? _primaryColor.withOpacity(0.10) : _primaryColor.withOpacity(0.05),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                  border: Border.all(color: _borderAccent.withOpacity(0.8)),
                ),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: corDestaque.withOpacity(0.7)),
                    ),
                    child: Text(
                      '${posicao}º',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: corDestaque),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirAbaTopClientes(List<Cliente> listaTop, NumberFormat moeda, Map<String, int> mapaVisitas, Map<String, double> mapaGastos) {
    final bool isGasto = _filtroTop == 'faturamento';
    final bool mostrarPodio = listaTop.length >= 3;
    final List<Cliente> listaRestante = mostrarPodio ? listaTop.sublist(3) : listaTop;

    // Insight automático de concentração VIP (Top 5)
    double totalPeriodo = 0.0;
    double totalTop5 = 0.0;
    for (int i = 0; i < listaTop.length; i++) {
      final v = mapaGastos[listaTop[i].id] ?? 0.0;
      totalPeriodo += v;
      if (i < 5) totalTop5 += v;
    }
    final int pctTop5 = totalPeriodo > 0 ? ((totalTop5 / totalPeriodo) * 100).round() : 0;

    Widget toggleMetric(String id, String label) {
      final sel = _filtroTop == id;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: () => setState(() => _filtroTop = id),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
            decoration: BoxDecoration(
              color: sel ? _primaryColor : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: sel ? FontWeight.bold : FontWeight.w600,
                color: sel ? Colors.white : _primaryColor,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Barra única compacta: Toggle Maior Gasto/Mais Visitas + Seletor de Período
          Row(
            children: [
              Expanded(
                flex: 6,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: _lightAccent,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: _borderAccent),
                  ),
                  child: Row(
                    children: [
                      toggleMetric('faturamento', 'Maior Gasto'),
                      toggleMetric('frequencia', 'Mais Visitas'),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: _borderAccent),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isDense: true,
                    value: _filtroTempoTop,
                    icon: const Icon(Icons.keyboard_arrow_down, size: 17, color: _primaryColor),
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: _primaryColor),
                    items: const [
                      DropdownMenuItem(value: 'sempre', child: Text('Todo Histórico')),
                      DropdownMenuItem(value: '6_meses', child: Text('Últimos 6 Meses')),
                      DropdownMenuItem(value: 'ano_atual', child: Text('Ano Atual')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _filtroTempoTop = val);
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Expanded(
            child: listaTop.isEmpty
                ? Center(child: Text('Nenhum agendamento confirmado no período.', style: TextStyle(color: Colors.grey.shade600)))
                : ListView(
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      // 🏆 PÓDIO VISUAL (TOP 3)
                      if (mostrarPodio) ...[
                        Container(
                          decoration: BoxDecoration(
                            color: _lightAccent.withOpacity(0.7),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _borderAccent),
                          ),
                          child: Column(
                            children: [
                              const Padding(
                                padding: EdgeInsets.fromLTRB(14, 12, 14, 8),
                                child: Row(
                                  children: [
                                    Text('🏆', style: TextStyle(fontSize: 14)),
                                    SizedBox(width: 6),
                                    Text(
                                      'TOP 3 CLIENTES DO PERÍODO',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: _primaryColor,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    // 2º Lugar (Esquerda)
                                    _buildColunaPodio(
                                      cliente: listaTop[1],
                                      posicao: 2,
                                      alturaPedestal: 42,
                                      valorPrincipal: isGasto
                                          ? moeda.format(mapaGastos[listaTop[1].id] ?? 0.0)
                                          : '${mapaVisitas[listaTop[1].id] ?? 0} visitas',
                                      subtitulo: isGasto
                                          ? '${mapaVisitas[listaTop[1].id] ?? 0} visitas'
                                          : moeda.format(mapaGastos[listaTop[1].id] ?? 0.0),
                                      corDestaque: Colors.blueGrey.shade500,
                                      medalha: '🥈',
                                    ),
                                    // 1º Lugar (Centro - Destaque)
                                    _buildColunaPodio(
                                      cliente: listaTop[0],
                                      posicao: 1,
                                      alturaPedestal: 60,
                                      valorPrincipal: isGasto
                                          ? moeda.format(mapaGastos[listaTop[0].id] ?? 0.0)
                                          : '${mapaVisitas[listaTop[0].id] ?? 0} visitas',
                                      subtitulo: isGasto
                                          ? '${mapaVisitas[listaTop[0].id] ?? 0} visitas'
                                          : moeda.format(mapaGastos[listaTop[0].id] ?? 0.0),
                                      corDestaque: Colors.amber.shade700,
                                      medalha: '🥇',
                                    ),
                                    // 3º Lugar (Direita)
                                    _buildColunaPodio(
                                      cliente: listaTop[2],
                                      posicao: 3,
                                      alturaPedestal: 30,
                                      valorPrincipal: isGasto
                                          ? moeda.format(mapaGastos[listaTop[2].id] ?? 0.0)
                                          : '${mapaVisitas[listaTop[2].id] ?? 0} visitas',
                                      subtitulo: isGasto
                                          ? '${mapaVisitas[listaTop[2].id] ?? 0} visitas'
                                          : moeda.format(mapaGastos[listaTop[2].id] ?? 0.0),
                                      corDestaque: Colors.brown.shade400,
                                      medalha: '🥉',
                                    ),
                                  ],
                                ),
                              ),
                              if (pctTop5 > 0)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.65),
                                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(15)),
                                    border: const Border(top: BorderSide(color: _borderAccent, width: 0.8)),
                                  ),
                                  child: Text(
                                    '📊 Top ${listaTop.length < 5 ? listaTop.length : 5} representam $pctTop5% do faturamento no período',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _primaryColor),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // 📋 LISTA A PARTIR DO 4º LUGAR (OU TODOS SE MENOS DE 3)
                      ...listaRestante.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final cliente = entry.value;
                        final rank = mostrarPodio ? idx + 4 : idx + 1;
                        final gasto = mapaGastos[cliente.id] ?? 0.0;
                        final visitas = mapaVisitas[cliente.id] ?? 0;
                        final ticket = visitas > 0 ? (gasto / visitas) : 0.0;

                        return Card(
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 10),
                          color: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: _borderAccent)),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => context.push('${AppRoutes.clienteHistorico}/${cliente.id}'),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 17,
                                    backgroundColor: _lightAccent,
                                    child: Text('$rankº', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _primaryColor)),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          cliente.nome,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: Color(0xFF1F2A22)),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          ticket > 0
                                              ? '${_formatarTelefone(cliente.telefone)} • Ticket R\$ ${ticket.toStringAsFixed(0)}'
                                              : _formatarTelefone(cliente.telefone),
                                          style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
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
                                          fontSize: 15,
                                          color: isGasto ? Colors.green.shade700 : _primaryColor,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        isGasto ? '$visitas ${visitas == 1 ? 'visita' : 'visitas'}' : moeda.format(gasto),
                                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _construirAbaRetencao(
    List<Cliente> listaBase,
    NumberFormat moeda,
    DateTime hojeZerado,
    Set<String> idsVip,
    Map<String, int> mapaVisitasSempre,
    Map<String, double> mapaGastosSempre,
    _MetricasClientesCalculadas metricas,
    bool carregandoMetricas,
  ) {
    final filtradosPorTempo = listaBase.where((c) {
      final dias = _diasDesdeUltimaRef(c, hojeZerado, metricas);
      if (_filtroRetencao == 'quentes') return dias >= 20 && dias <= 35;
      if (_filtroRetencao == '20') return dias >= 20 && dias <= 29;
      if (_filtroRetencao == '30') return dias == 30 || dias == 31;
      if (_filtroRetencao == '31_mais') return dias > 31;
      return true;
    }).toList();

    final textoBusca = _buscaController.text.trim().toLowerCase();
    final buscaDigitos = textoBusca.replaceAll(RegExp(r'[^0-9]'), '');

    final filtradosBusca = textoBusca.isEmpty
        ? filtradosPorTempo
        : filtradosPorTempo.where((c) {
            final matchNome = c.nome.toLowerCase().contains(textoBusca);
            final telDigitos = c.telefone.replaceAll(RegExp(r'[^0-9]'), '');
            return matchNome || c.telefone.toLowerCase().contains(textoBusca) || (buscaDigitos.isNotEmpty && telDigitos.contains(buscaDigitos));
          }).toList();

    final List<Cliente> filaFaltaChamar = [];
    final List<Cliente> filaChamadas = [];
    final List<Cliente> filaPausadas = [];
    for (final c in filtradosBusca) {
      if (_estaPausada(c.id)) {
        filaPausadas.add(c);
      } else if (_foiChamadaRecentemente(c.id, hojeZerado)) {
        filaChamadas.add(c);
      } else {
        filaFaltaChamar.add(c);
      }
    }

    final quentesPendentes = listaBase.where((c) {
      if (_estaPausada(c.id) || _foiChamadaRecentemente(c.id, hojeZerado)) return false;
      final dias = _diasDesdeUltimaRef(c, hojeZerado, metricas);
      return dias >= 20 && dias <= 35;
    }).toList();

    final pendentesTotais = listaBase.where((c) => !_estaPausada(c.id) && !_foiChamadaRecentemente(c.id, hojeZerado)).toList();
    final basePotencial = quentesPendentes.isNotEmpty ? quentesPendentes : pendentesTotais;
    double valorPotencial = 0.0;
    for (final c in basePotencial) {
      valorPotencial += _obterTicketMedio(c, mapaVisitasSempre, mapaGastosSempre);
    }

    final String subtituloPotencial = quentesPendentes.isNotEmpty
        ? '${quentesPendentes.length} ${quentesPendentes.length == 1 ? 'quente' : 'quentes'} (20–35d)'
        : (pendentesTotais.isNotEmpty ? '${pendentesTotais.length} aguardando contato' : 'Fila de retorno em dia! 🎉');

    final List<Cliente> listaExibida = _subAbaRetencao == 'chamadas'
        ? List<Cliente>.from(filaChamadas)
        : (_subAbaRetencao == 'pausadas' ? List<Cliente>.from(filaPausadas) : List<Cliente>.from(filaFaltaChamar));

    if (_subAbaRetencao == 'chamadas') {
      listaExibida.sort((a, b) => (_controleRetencao[b.id]?.ultimaChamada ?? DateTime(2000)).compareTo(_controleRetencao[a.id]?.ultimaChamada ?? DateTime(2000)));
    } else if (_ordenacaoRetencao == 'maior_ticket') {
      listaExibida.sort((a, b) => _obterTicketMedio(b, mapaVisitasSempre, mapaGastosSempre).compareTo(_obterTicketMedio(a, mapaVisitasSempre, mapaGastosSempre)));
    } else if (_ordenacaoRetencao == 'mais_antigas') {
      listaExibida.sort((a, b) => _diasDesdeUltimaRef(b, hojeZerado, metricas).compareTo(_diasDesdeUltimaRef(a, hojeZerado, metricas)));
    } else {
      listaExibida.sort((a, b) {
        final dA = _diasDesdeUltimaRef(a, hojeZerado, metricas);
        final dB = _diasDesdeUltimaRef(b, hojeZerado, metricas);
        final quenteA = dA >= 20 && dA <= 35;
        final quenteB = dB >= 20 && dB <= 35;
        if (quenteA != quenteB) return quenteA ? -1 : 1;
        final vipA = idsVip.contains(a.id);
        final vipB = idsVip.contains(b.id);
        if (vipA != vipB) return vipA ? -1 : 1;
        if (dA != dB) return dA.compareTo(dB);
        return _obterTicketMedio(b, mapaVisitasSempre, mapaGastosSempre).compareTo(_obterTicketMedio(a, mapaVisitasSempre, mapaGastosSempre));
      });
    }

    final filtrosAtivos = _contarFiltrosAtivosRetencao();
    final moedaInteira = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$', decimalDigits: 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: _primaryColor,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: _primaryColor.withOpacity(0.16), blurRadius: 8, offset: const Offset(0, 3))],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Potencial de Recuperação', style: TextStyle(fontSize: 11.5, color: Colors.white70, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 3),
                      Text(subtituloPotencial, style: const TextStyle(fontSize: 14.5, color: Colors.white, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(valorPotencial > 0 ? moedaInteira.format(valorPotencial) : 'R\$ 0', style: const TextStyle(fontSize: 19, color: Colors.white, fontWeight: FontWeight.w800)),
                    const Text('estimado', style: TextStyle(fontSize: 10.5, color: Colors.white70)),
                  ],
                ),
              ],
            ),
          ),
        ),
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
                    suffixIcon: textoBusca.isNotEmpty ? IconButton(icon: const Icon(Icons.clear, size: 18, color: Colors.grey), onPressed: () { _buscaController.clear(); setState(() {}); }) : null,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _borderAccent)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _borderAccent)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _primaryColor, width: 1.5)),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _primaryColor, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  onPressed: _abrirModalFiltrosRetencao,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.tune, size: 18),
                      const SizedBox(width: 6),
                      const Text('Filtros', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      if (filtrosAtivos > 0) ...[
                        const SizedBox(width: 6),
                        Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: Colors.white.withOpacity(0.22), borderRadius: BorderRadius.circular(10)), child: Text('$filtrosAtivos', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white))),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (filtrosAtivos > 0)
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                if (_filtroRetencao != 'todos_risco') _buildChipFiltroAtivo(_rotuloFiltroRetencao(), () => setState(() => _filtroRetencao = 'todos_risco')),
                if (_ordenacaoRetencao != 'quentes_vip') _buildChipFiltroAtivo(_rotuloOrdenacaoRetencao(), () => setState(() => _ordenacaoRetencao = 'quentes_vip')),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
          child: Row(
            children: [
              _buildSubFiltroChipRetencao(id: 'falta_chamar', label: 'Falta chamar (${filaFaltaChamar.length})', mostrarPonto: true),
              const SizedBox(width: 6),
              _buildSubFiltroChipRetencao(id: 'chamadas', label: 'Chamadas (${filaChamadas.length})', mostrarPonto: false),
              const SizedBox(width: 6),
              _buildSubFiltroChipRetencao(id: 'pausadas', label: 'Pausadas (${filaPausadas.length})', mostrarPonto: false),
            ],
          ),
        ),
        Expanded(
          child: listaExibida.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _subAbaRetencao == 'chamadas'
                          ? 'Nenhuma cliente marcada como chamada nos últimos 15 dias.'
                          : (_subAbaRetencao == 'pausadas' ? 'Nenhuma cliente pausada na retenção.' : 'Nenhuma cliente pendente de contato nesta faixa! Parabéns! 🎉'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _subAbaRetencao == 'falta_chamar' ? Colors.green.shade700 : Colors.grey.shade600, fontWeight: FontWeight.bold),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: listaExibida.length,
                  itemBuilder: (context, index) {
                    final c = listaExibida[index];
                    return _buildCartaoRetencao(c, hojeZerado, idsVip.contains(c.id), _obterTicketMedio(c, mapaVisitasSempre, mapaGastosSempre), metricas, carregandoMetricas);
                  },
                ),
        ),
      ],
    );
  }

  void _abrirModalAbordagemWhatsApp(Cliente cliente, int dias) {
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
                onTap: () { Navigator.pop(ctx); WhatsAppService.enviarRetencao(telefone: cliente.telefone, nomeCliente: cliente.nome, diasAusente: dias, variante: 1); _marcarComoChamada(cliente); },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const CircleAvatar(backgroundColor: Colors.orange, child: Icon(Icons.card_giftcard, color: Colors.white, size: 20)),
                title: const Text('Opção 2: Novidades / Mimo', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Atraia com uma promoção ou novidade.'),
                onTap: () { Navigator.pop(ctx); WhatsAppService.enviarRetencao(telefone: cliente.telefone, nomeCliente: cliente.nome, diasAusente: dias, variante: 2); _marcarComoChamada(cliente); },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const CircleAvatar(backgroundColor: Colors.blue, child: Icon(Icons.help_outline, color: Colors.white, size: 20)),
                title: const Text('Opção 3: Feedback', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Pergunte carinhosamente o motivo da ausência.'),
                onTap: () { Navigator.pop(ctx); WhatsAppService.enviarRetencao(telefone: cliente.telefone, nomeCliente: cliente.nome, diasAusente: dias, variante: 3); _marcarComoChamada(cliente); },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCartaoRetencao(
    Cliente cliente,
    DateTime hojeZerado,
    bool ehVip,
    double ticketMedio,
    _MetricasClientesCalculadas metricas,
    bool carregandoMetricas,
  ) {
    final dias = _diasDesdeUltimaRef(cliente, hojeZerado, metricas);
    final pausada = _estaPausada(cliente.id);
    final diasChamada = _diasDesdeUltimaChamada(cliente.id, hojeZerado);
    final chamadaRecente = !pausada && diasChamada != null && diasChamada < 15;
    final ehQuente = dias >= 20 && dias <= 35;

    final Color corBorda = chamadaRecente ? _borderAccent : (pausada ? Colors.grey.shade300 : (ehQuente ? Colors.orange.shade300 : Colors.red.shade200));
    final ultimosServicos = metricas.ultimosServicosPorCliente[cliente.id];
    final ticketTexto = ticketMedio > 0 ? ' • Ticket R\$ ${ticketMedio.toStringAsFixed(0)}' : '';
    final diasSufixo = (chamadaRecente || pausada) ? ' • ${dias}d' : '';

    Widget badgeStatus;
    if (pausada) {
      badgeStatus = Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(8)), child: Text('⏸ Pausada', style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.bold, fontSize: 10.5)));
    } else if (chamadaRecente) {
      badgeStatus = Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.green.shade200)), child: Text(_rotuloChamadaRecente(diasChamada ?? 0), style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.bold, fontSize: 10.5)));
    } else if (ehQuente) {
      badgeStatus = Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.orange.shade200)), child: Text('🔥 $dias dias', style: TextStyle(color: Colors.orange.shade900, fontWeight: FontWeight.bold, fontSize: 10.5)));
    } else {
      badgeStatus = Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.red.shade200)), child: Text('⏳ $dias dias (CRÍTICO)', style: TextStyle(color: Colors.red.shade800, fontWeight: FontWeight.bold, fontSize: 10.5)));
    }

    return Card(
      elevation: 0,
      color: chamadaRecente ? const Color(0xFFFAFBF9) : Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: corBorda)),
      child: Padding(
        padding: const EdgeInsets.all(13.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CircleAvatar(radius: 19, backgroundColor: _lightAccent, child: Text(_obterIniciais(cliente.nome), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: _primaryColor))),
                    if (chamadaRecente)
                      Positioned(right: -2, bottom: -2, child: Container(width: 15, height: 15, decoration: BoxDecoration(color: Colors.green.shade600, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.8)), child: const Icon(Icons.check, size: 9, color: Colors.white)))
                    else if (ehVip)
                      Positioned(right: -2, bottom: -2, child: Container(width: 15, height: 15, decoration: BoxDecoration(color: Colors.amber.shade700, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.8)), child: const Icon(Icons.star, size: 9, color: Colors.white))),
                  ],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Nome completo com largura livre
                      Text(
                        cliente.nome,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1F2A22), height: 1.2),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      // Badges VIP + Status/Dias abaixo do nome (nunca espremem o sobrenome)
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          badgeStatus,
                          if (ehVip)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                              decoration: BoxDecoration(color: Colors.amber.shade100, borderRadius: BorderRadius.circular(8)),
                              child: Text('★ VIP', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.amber.shade900)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text('${_formatarTelefone(cliente.telefone)}$ticketTexto$diasSufixo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.grey.shade700), maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 3),
                      if (carregandoMetricas)
                        const Text('Carregando últimos procedimentos...', style: TextStyle(fontSize: 11.5, color: Colors.grey))
                      else if (ultimosServicos != null && ultimosServicos.isNotEmpty)
                        Text('💅 Último: $ultimosServicos', style: TextStyle(fontSize: 11.5, color: Colors.grey.shade800), maxLines: 1, overflow: TextOverflow.ellipsis)
                      else
                        const Text('Nenhum procedimento concluído registrado.', style: TextStyle(fontSize: 11.5, color: Colors.grey)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: (chamadaRecente || pausada)
                      ? OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(foregroundColor: _primaryColor, backgroundColor: _lightAccent.withOpacity(0.55), side: const BorderSide(color: _borderAccent), visualDensity: VisualDensity.compact, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                          icon: const Icon(Icons.chat_bubble_outline, size: 15),
                          label: const Text('Chamar de novo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          onPressed: () => _abrirModalAbordagemWhatsApp(cliente, dias),
                        )
                      : FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: Colors.green.shade600, visualDensity: VisualDensity.compact, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                          icon: const Icon(Icons.wechat, size: 17),
                          label: const Text('WhatsApp', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                          onPressed: () => _abrirModalAbordagemWhatsApp(cliente, dias),
                        ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: _primaryColor, side: const BorderSide(color: _borderAccent), visualDensity: VisualDensity.compact, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    icon: const Icon(Icons.history, size: 16),
                    label: const Text('Histórico', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                    onPressed: () => context.push('${AppRoutes.clienteHistorico}/${cliente.id}'),
                  ),
                ),
                const SizedBox(width: 2),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 190),
                  icon: Icon(Icons.more_vert, size: 20, color: Colors.grey.shade700),
                  onSelected: (acao) {
                    if (acao == 'marcar_chamada') _marcarComoChamada(cliente);
                    if (acao == 'desmarcar_chamada') _limparChamada(cliente);
                    if (acao == 'pausar') _alterarPausaRetencao(cliente, true);
                    if (acao == 'reativar') _alterarPausaRetencao(cliente, false);
                    if (acao == 'editar') context.push('${AppRoutes.clienteEditar}/${cliente.id}');
                  },
                  itemBuilder: (ctx) => [
                    if (!pausada && !chamadaRecente)
                      const PopupMenuItem(value: 'marcar_chamada', child: Row(children: [Icon(Icons.check, size: 18, color: _primaryColor), SizedBox(width: 10), Text('Marcar como chamada')])),
                    if (!pausada && chamadaRecente)
                      const PopupMenuItem(value: 'desmarcar_chamada', child: Row(children: [Icon(Icons.undo, size: 18, color: _primaryColor), SizedBox(width: 10), Text('Voltar para "Falta chamar"')])),
                    if (!pausada)
                      PopupMenuItem(value: 'pausar', child: Row(children: [Icon(Icons.pause_circle_outline, size: 18, color: Colors.grey.shade800), const SizedBox(width: 10), const Text('Pausar da retenção')]))
                    else
                      const PopupMenuItem(value: 'reativar', child: Row(children: [Icon(Icons.play_circle_outline, size: 18, color: _primaryColor), SizedBox(width: 10), Text('Reativar na retenção')])),
                    const PopupMenuDivider(),
                    const PopupMenuItem(value: 'editar', child: Row(children: [Icon(Icons.edit_outlined, size: 18, color: _primaryColor), SizedBox(width: 10), Text('Editar cadastro')])),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
