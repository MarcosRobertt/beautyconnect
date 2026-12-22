import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../controllers/despesa_controller.dart';
import '../models/despesa.dart';

class DespesasScreen extends ConsumerStatefulWidget {
  const DespesasScreen({super.key});
  @override
  ConsumerState<DespesasScreen> createState() => _DespesasScreenState();
}

class _DespesasScreenState extends ConsumerState<DespesasScreen> {
  DateTime _mesSelecionado = DateTime(DateTime.now().year, DateTime.now().month, 1);
  String _filtroStatus = 'TODAS';
  String _filtroCategoria = 'TODAS';

  // 🎨 IDENTIDADE VISUAL (VERDE CONDEZA)
  final Color _primaryColor = const Color(0xFF627970);
  final Color _lightAccent = const Color(0xFFEAF0EE);
  final Color _borderAccent = const Color(0xFFC4D1CC);

  // 🎯 Controlador para a barra de pesquisa
  final TextEditingController _buscaController = TextEditingController();

  // 🛡️ Categorias da tela
  final List<String> _categorias = [
    'Insumos Studio',
    'Insumos de Atendimento',
    'Estrutura & Ocupação',
    'Equipamentos & Manutenção',
    'Taxas & Tarifas Financeiras',
    'Marketing & Divulgação',
    'Sistemas & Operacional',
    'Retirada & Pró-Labore',
    'Despesas Gerais',
    'Ajuste de Caixa / Estorno',
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(despesaControllerProvider.notifier).carregarDespesasMes(_mesSelecionado));
  }

  @override
  void dispose() {
    _buscaController.dispose();
    super.dispose();
  }

  int _contarFiltrosAtivos() {
    int total = 0;
    if (_filtroStatus != 'TODAS') total++;
    if (_filtroCategoria != 'TODAS') total++;
    return total;
  }

  String _textoStatusChip() {
    if (_filtroStatus == 'PAGAS') return 'Apenas Pagas';
    if (_filtroStatus == 'NAO_PAGAS') return 'Apenas Não Pagas';
    return 'Todas';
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
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _primaryColor),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: onRemove,
            child: Icon(Icons.close, size: 15, color: _primaryColor),
          ),
        ],
      ),
    );
  }

  Future<void> _selecionarMesNoCalendario() async {
    final dataSelecionada = await showDatePicker(
      context: context,
      initialDate: _mesSelecionado,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'IR PARA O MÊS',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(primary: _primaryColor),
          ),
          child: child!,
        );
      },
    );
    if (dataSelecionada != null && mounted) {
      final novoMes = DateTime(dataSelecionada.year, dataSelecionada.month, 1);
      setState(() => _mesSelecionado = novoMes);
      ref.read(despesaControllerProvider.notifier).carregarDespesasMes(novoMes);
    }
  }

  void _abrirModalFiltros() {
    String tempStatus = _filtroStatus;
    String tempCategoria = _filtroCategoria;

    final opcoesStatus = [
      {'id': 'TODAS', 'label': 'Todas'},
      {'id': 'PAGAS', 'label': 'Apenas Pagas'},
      {'id': 'NAO_PAGAS', 'label': 'Apenas Não Pagas'},
    ];

    final opcoesCategorias = ['TODAS', ..._categorias];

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
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.85,
                ),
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
                          Text(
                            'Filtrar Despesas',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _primaryColor),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.black54),
                            onPressed: () => Navigator.pop(modalContext),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // STATUS
                      const Text('Status', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: opcoesStatus.map((op) {
                          final id = op['id']!;
                          final label = op['label']!;
                          final isSelected = tempStatus == id;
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
                              if (selected) setModalState(() => tempStatus = id);
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),

                      // CATEGORIA
                      const Text('Categoria', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: opcoesCategorias.map((cat) {
                          final isSelected = tempCategoria == cat;
                          final label = cat == 'TODAS' ? 'Todas as Categorias' : cat;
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
                              if (selected) setModalState(() => tempCategoria = cat);
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 24),

                      // AÇÕES DO MODAL
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _primaryColor,
                                side: BorderSide(color: _primaryColor),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                              ),
                              onPressed: () {
                                setModalState(() {
                                  tempStatus = 'TODAS';
                                  tempCategoria = 'TODAS';
                                });
                                setState(() {
                                  _filtroStatus = 'TODAS';
                                  _filtroCategoria = 'TODAS';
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
                                  _filtroStatus = tempStatus;
                                  _filtroCategoria = tempCategoria;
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
              ),
            );
          },
        );
      },
    );
  }

  void _abrirModalNovaDespesa() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) => _FormularioDespesa(categorias: _categorias, mesReferencia: _mesSelecionado),
    );
  }

  void _abrirModalEdicao(Despesa despesa) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) => _FormularioDespesa(
        categorias: _categorias,
        mesReferencia: _mesSelecionado,
        despesaEdit: despesa,
        onExcluir: () {
          Navigator.pop(context);
          _confirmarExclusao(despesa.id);
        },
        onCopiar: () async {
          await ref.read(despesaControllerProvider.notifier).duplicarDespesaProximoMes(despesa, _mesSelecionado);
          if (mounted) {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copiada para o próximo mês! 📋')));
          }
        },
      ),
    );
  }

  void _confirmarExclusao(String id) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir Despesa'),
        content: const Text('Tem certeza que deseja remover este lançamento?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCELAR')),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(despesaControllerProvider.notifier).excluirDespesa(id, _mesSelecionado);
            },
            child: const Text('EXCLUIR', style: TextStyle(color: Colors.red)),
          )
        ],
      ),
    );
  }

  void _alternarStatusPagamentoRapido(Despesa d) {
    if (d.status == 'PAGO') {
      final atualizada = Despesa(
        id: d.id, descricao: d.descricao, valor: d.valor, categoria: d.categoria,
        tipo: d.tipo, dataVencimento: d.dataVencimento,
        dataPagamento: null, status: 'PENDENTE',
        parcelaAtual: d.parcelaAtual, totalParcelas: d.totalParcelas,
        idAgrupador: d.idAgrupador, formaPagamento: null,
      );
      ref.read(despesaControllerProvider.notifier).salvarDespesa(atualizada).then((_) {
        ref.read(despesaControllerProvider.notifier).carregarDespesasMes(_mesSelecionado);
      });
    } else {
      String formaSelecionada = 'Pix';
      final List<String> formas = ['Pix', 'Dinheiro', 'Cartão de Débito', 'Cartão de Crédito', 'Boleto', 'Outros'];

      showDialog(
        context: context,
        builder: (ctx) {
          return StatefulBuilder(
            builder: (context, setStateDialog) {
              return AlertDialog(
                title: const Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green),
                    SizedBox(width: 8),
                    Text('Confirmar Baixa', style: TextStyle(fontSize: 18)),
                  ],
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Como a despesa "${d.descricao}" foi paga?'),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      decoration: const InputDecoration(
                        labelText: 'Forma de Pagamento',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.payments_outlined),
                      ),
                      value: formaSelecionada,
                      items: formas.map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
                      onChanged: (val) => setStateDialog(() => formaSelecionada = val!),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Colors.green),
                    onPressed: () {
                      Navigator.pop(ctx);

                      final atualizada = Despesa(
                        id: d.id, descricao: d.descricao, valor: d.valor, categoria: d.categoria,
                        tipo: d.tipo, dataVencimento: d.dataVencimento,
                        dataPagamento: DateTime.now(),
                        status: 'PAGO',
                        parcelaAtual: d.parcelaAtual, totalParcelas: d.totalParcelas,
                        idAgrupador: d.idAgrupador,
                        formaPagamento: formaSelecionada,
                      );

                      ref.read(despesaControllerProvider.notifier).salvarDespesa(atualizada).then((_) {
                        ref.read(despesaControllerProvider.notifier).carregarDespesasMes(_mesSelecionado);
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Despesa paga com sucesso!'), backgroundColor: Colors.green));
                      });
                    },
                    child: const Text('Confirmar'),
                  ),
                ],
              );
            }
          );
        }
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final despesasAsync = ref.watch(despesaControllerProvider);
    final filtrosAtivos = _contarFiltrosAtivos();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F4), // Fundo Creme Condeza
      appBar: AppBar(
        title: const Text('Gestão de Despesas', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
        actions: [
          IconButton(
            icon: Icon(Icons.add_circle, color: _primaryColor, size: 28),
            onPressed: _abrirModalNovaDespesa,
          )
        ],
      ),
      body: despesasAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: _primaryColor)),
        error: (e, _) => Center(child: Text('Erro: $e')),
        data: (despesasRaw) {
          final textoBusca = _buscaController.text.trim().toLowerCase();

          final despesasFiltradas = despesasRaw.where((d) {
            final bateNome = textoBusca.isEmpty || d.descricao.toLowerCase().contains(textoBusca);

            final bateStatus = _filtroStatus == 'TODAS' ||
                (_filtroStatus == 'PAGAS' && d.status == 'PAGO') ||
                (_filtroStatus == 'NAO_PAGAS' && d.status == 'PENDENTE');
            final bateCategoria = _filtroCategoria == 'TODAS' || d.categoria == _filtroCategoria;

            return bateNome && bateStatus && bateCategoria;
          }).toList();

          final totalFiltrado = despesasFiltradas.fold(0.0, (sum, item) => sum + item.valor);
          final totalAPagarFiltrado = despesasFiltradas
              .where((d) => d.status == 'PENDENTE')
              .fold(0.0, (sum, item) => sum + item.valor);

          return Column(
            children: [
              // 📅 SELETOR DE MÊS COM CALENDÁRIO
              Container(
                color: Colors.white,
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: Icon(Icons.chevron_left, color: _primaryColor),
                      onPressed: () {
                        final novoMes = DateTime(_mesSelecionado.year, _mesSelecionado.month - 1, 1);
                        setState(() => _mesSelecionado = novoMes);
                        ref.read(despesaControllerProvider.notifier).carregarDespesasMes(novoMes);
                      },
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: _selecionarMesNoCalendario,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.calendar_month_outlined, size: 18, color: _primaryColor),
                            const SizedBox(width: 6),
                            Text(
                              DateFormat('MMMM yyyy', 'pt_BR').format(_mesSelecionado).toUpperCase(),
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: _primaryColor),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.arrow_drop_down, color: _primaryColor),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.chevron_right, color: _primaryColor),
                      onPressed: () {
                        final novoMes = DateTime(_mesSelecionado.year, _mesSelecionado.month + 1, 1);
                        setState(() => _mesSelecionado = novoMes);
                        ref.read(despesaControllerProvider.notifier).carregarDespesasMes(novoMes);
                      },
                    ),
                  ],
                ),
              ),

              Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                color: Colors.white,
                child: Column(
                  children: [
                    // 🔍 BUSCA + BOTÃO DE FILTROS COMPACTO
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _buscaController,
                            decoration: InputDecoration(
                              hintText: 'Buscar despesa pelo nome...',
                              prefixIcon: Icon(Icons.search, color: _primaryColor),
                              suffixIcon: textoBusca.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, color: Colors.grey),
                                      onPressed: () {
                                        _buscaController.clear();
                                        setState(() {});
                                      },
                                    )
                                  : null,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: _borderAccent),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: _borderAccent),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: _primaryColor, width: 1.5),
                              ),
                              contentPadding: const EdgeInsets.symmetric(vertical: 0),
                              filled: true,
                              fillColor: const Color(0xFFF7F8F4),
                            ),
                            onChanged: (_) => setState(() {}),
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

                    // 🏷️ CHIPS ATIVOS SOB DEMANDA
                    if (filtrosAtivos > 0) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 34,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            if (_filtroStatus != 'TODAS')
                              _buildChipFiltroAtivo(_textoStatusChip(), () {
                                setState(() => _filtroStatus = 'TODAS');
                              }),
                            if (_filtroCategoria != 'TODAS')
                              _buildChipFiltroAtivo(_filtroCategoria, () {
                                setState(() => _filtroCategoria = 'TODAS');
                              }),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _CardResumo(titulo: 'Total (Filtrado)', valor: totalFiltrado, cor: Colors.blueGrey)),
                        const SizedBox(width: 12),
                        Expanded(child: _CardResumo(titulo: 'A Pagar', valor: totalAPagarFiltrado, cor: Colors.redAccent)),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: despesasFiltradas.isEmpty
                    ? Center(child: Text(textoBusca.isNotEmpty ? 'Nenhuma despesa com esse nome.' : 'Nenhuma despesa encontrada.', style: TextStyle(color: Colors.grey.shade600)))
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: despesasFiltradas.length,
                        itemBuilder: (context, index) {
                          final d = despesasFiltradas[index];
                          final subtipo = d.tipo == 'PARCELADA' ? 'PARCELADA (${d.parcelaAtual}/${d.totalParcelas})' : d.tipo;
                          final pago = d.status == 'PAGO';

                          final txtFormaPgto = pago ? ' • 💳 ${d.formaPagamento ?? "Não informado"}' : '';

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade200)),
                            child: ListTile(
                              onTap: () => _abrirModalEdicao(d),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              trailing: const Icon(Icons.edit_outlined, color: Colors.grey, size: 20),
                              title: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(child: Text(d.descricao, style: const TextStyle(fontWeight: FontWeight.bold))),
                                  Text('R\$ ${d.valor.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                ],
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 8.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('🏷️ $subtipo • ${d.categoria}$txtFormaPgto', style: const TextStyle(fontSize: 11)),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Icon(Icons.calendar_today, size: 12, color: Colors.grey.shade600),
                                        const SizedBox(width: 4),
                                        Text(DateFormat('dd/MM').format(d.dataVencimento), style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                                        const Spacer(),

                                        InkWell(
                                          onTap: () => _alternarStatusPagamentoRapido(d),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(color: pago ? Colors.green.shade50 : Colors.orange.shade50, borderRadius: BorderRadius.circular(6)),
                                            child: Text(pago ? 'PAGO ✅' : 'MARCAR PAGO ⏳', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: pago ? Colors.green.shade700 : Colors.orange.shade700)),
                                          ),
                                        ),
                                      ],
                                    )
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              )
            ],
          );
        },
      ),
    );
  }
}

class _CardResumo extends StatelessWidget {
  final String titulo;
  final double valor;
  final Color cor;

  const _CardResumo({required this.titulo, required this.valor, required this.cor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade200)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          const SizedBox(height: 8),
          Text('R\$ ${valor.toStringAsFixed(2)}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: cor)),
        ],
      ),
    );
  }
}

class _FormularioDespesa extends ConsumerStatefulWidget {
  final List<String> categorias;
  final DateTime mesReferencia;
  final Despesa? despesaEdit;
  final VoidCallback? onExcluir;
  final VoidCallback? onCopiar;

  const _FormularioDespesa({
    required this.categorias,
    required this.mesReferencia,
    this.despesaEdit,
    this.onExcluir,
    this.onCopiar
  });

  @override
  ConsumerState<_FormularioDespesa> createState() => _FormularioDespesaState();
}

class _FormularioDespesaState extends ConsumerState<_FormularioDespesa> {
  String _tipo = 'REGULAR';
  String? _categoriaSelecionada;
  final _descController = TextEditingController();
  final _valorController = TextEditingController();
  final _parcelasController = TextEditingController(text: '1');
  bool _pago = false;
  bool _salvando = false;
  late DateTime _dataSelecionada;

  String _formaPagamento = 'Pix';
  final List<String> _formasDePagamentoDisponiveis = [
    'Pix', 'Dinheiro', 'Cartão de Débito', 'Cartão de Crédito', 'Boleto', 'Outros'
  ];

  @override
  void initState() {
    super.initState();

    if (widget.despesaEdit != null) {
      final d = widget.despesaEdit!;
      _descController.text = d.descricao;
      _valorController.text = d.valor.toStringAsFixed(2).replaceAll('.', ',');
      _categoriaSelecionada = d.categoria;
      _tipo = d.tipo == 'PARCELADA' ? 'PARCELADA' : d.tipo;
      _pago = d.status == 'PAGO';
      _dataSelecionada = d.dataVencimento;
      if (d.totalParcelas != null) {
        _parcelasController.text = d.totalParcelas.toString();
      }

      if (d.formaPagamento != null) {
        if (!_formasDePagamentoDisponiveis.contains(d.formaPagamento)) {
          _formasDePagamentoDisponiveis.add(d.formaPagamento!);
        }
        _formaPagamento = d.formaPagamento!;
      }
    } else {
      final hoje = DateTime.now();
      if (widget.mesReferencia.year == hoje.year && widget.mesReferencia.month == hoje.month) {
        _dataSelecionada = hoje;
      } else {
        _dataSelecionada = DateTime(widget.mesReferencia.year, widget.mesReferencia.month, 1);
      }
    }
  }

  void _salvar() async {
    if (_descController.text.isEmpty || _valorController.text.isEmpty || _categoriaSelecionada == null) return;

    setState(() => _salvando = true);
    final valorStr = _valorController.text.replaceAll(',', '.');

    final despesa = Despesa(
      id: widget.despesaEdit?.id ?? '',
      descricao: _descController.text.trim(),
      valor: double.tryParse(valorStr) ?? 0.0,
      categoria: _categoriaSelecionada!,
      tipo: _tipo,
      dataVencimento: _dataSelecionada,
      dataPagamento: _pago ? _dataSelecionada : null,
      status: _pago ? 'PAGO' : 'PENDENTE',
      totalParcelas: widget.despesaEdit?.totalParcelas ?? (_tipo == 'PARCELADA' ? int.tryParse(_parcelasController.text) : null),
      parcelaAtual: widget.despesaEdit?.parcelaAtual,
      idAgrupador: widget.despesaEdit?.idAgrupador,
      formaPagamento: _pago ? _formaPagamento : null,
    );

    await ref.read(despesaControllerProvider.notifier).salvarDespesa(despesa);
    await ref.read(despesaControllerProvider.notifier).carregarDespesasMes(widget.mesReferencia, forcarServidor: true);

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final ehEdicao = widget.despesaEdit != null;
    const primaryColor = Color(0xFF627970);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                ehEdicao ? '✏️ Editar Despesa' : '➕ Nova Despesa',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryColor)
              ),
              if (ehEdicao)
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.copy_rounded, color: Colors.blueGrey),
                      tooltip: 'Copiar para o próximo mês',
                      onPressed: widget.onCopiar,
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                      tooltip: 'Excluir Lançamento',
                      onPressed: widget.onExcluir,
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),

          InkWell(
            onTap: () async {
              final dt = await showDatePicker(
                context: context,
                initialDate: _dataSelecionada,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
                builder: (context, child) {
                  return Theme(
                    data: Theme.of(context).copyWith(
                      colorScheme: const ColorScheme.light(primary: primaryColor),
                    ),
                    child: child!,
                  );
                },
              );
              if (dt != null) setState(() => _dataSelecionada = dt);
            },
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Data de Vencimento (Saída do Dinheiro)',
                border: OutlineInputBorder(),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(DateFormat('dd/MM/yyyy').format(_dataSelecionada), style: const TextStyle(fontSize: 16)),
                  const Icon(Icons.calendar_today, size: 20, color: Colors.grey),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _descController,
            decoration: const InputDecoration(labelText: 'Descrição', border: OutlineInputBorder()),
            textCapitalization: TextCapitalization.sentences
          ),
          const SizedBox(height: 16),

          IgnorePointer(
            ignoring: ehEdicao,
            child: Opacity(
              opacity: ehEdicao ? 0.6 : 1.0,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'REGULAR', label: Text('Regular')),
                  ButtonSegment(value: 'FIXA', label: Text('Fixa')),
                  ButtonSegment(value: 'PARCELADA', label: Text('Parcelada')),
                ],
                selected: {_tipo},
                onSelectionChanged: (val) => setState(() => _tipo = val.first),
              ),
            ),
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(child: TextField(
                controller: _valorController,
                decoration: const InputDecoration(labelText: 'Valor Total (R\$)', border: OutlineInputBorder()),
                keyboardType: const TextInputType.numberWithOptions(decimal: true)
              )),
              if (_tipo == 'PARCELADA') ...[
                const SizedBox(width: 12),
                Expanded(child: TextField(
                  controller: _parcelasController,
                  decoration: const InputDecoration(labelText: 'Nº Parcelas', border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                  enabled: !ehEdicao,
                )),
              ]
            ],
          ),
          const SizedBox(height: 16),

          DropdownButtonFormField<String>(
            decoration: const InputDecoration(labelText: 'Categoria', border: OutlineInputBorder()),
            value: _categoriaSelecionada,
            items: widget.categorias.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
            onChanged: (val) => setState(() => _categoriaSelecionada = val),
          ),
          const SizedBox(height: 16),

          SwitchListTile(
            title: const Text('Já está pago?'),
            value: _pago,
            onChanged: (val) => setState(() => _pago = val),
            activeColor: primaryColor,
            contentPadding: EdgeInsets.zero,
          ),

          if (_pago) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              decoration: const InputDecoration(
                labelText: 'Forma de Pagamento',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.payments_outlined),
              ),
              value: _formaPagamento,
              items: _formasDePagamentoDisponiveis.map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
              onChanged: (val) => setState(() => _formaPagamento = val!),
            ),
          ],

          const SizedBox(height: 24),

          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCELAR')),
              const SizedBox(width: 12),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: primaryColor),
                onPressed: _salvando ? null : _salvar,
                child: _salvando
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text(ehEdicao ? 'ATUALIZAR' : 'SALVAR')
              ),
            ],
          )
        ],
      ),
    );
  }
}
