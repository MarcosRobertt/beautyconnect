import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../controllers/estoque_controller.dart';
import '../models/insumo.dart';

class EstoqueScreen extends ConsumerStatefulWidget {
  const EstoqueScreen({super.key});

  @override
  ConsumerState<EstoqueScreen> createState() => _EstoqueScreenState();
}

class _EstoqueScreenState extends ConsumerState<EstoqueScreen> {
  String _filtroBusca = '';
  String _categoriaSelecionada = 'Todas';
  bool _mostrarApenasAlertas = false;
  String _periodoCompraFiltro = 'Todos';
  DateTime? _dataCompraInicio;
  DateTime? _dataCompraFim;
  DateTime _mesFiltro = DateTime(DateTime.now().year, DateTime.now().month, 1);

  // 🎨 NOVA IDENTIDADE VISUAL (VERDE SÁLVIA)
  final Color _primaryColor = const Color(0xFF3A4E40); // Verde Escuro Principal
  final Color _lightAccent = const Color(0xFFE8EFEA);  // Verde Claro (Fundos)
  final Color _borderAccent = const Color(0xFFB5C4B9); // Verde Intermédio (Bordas)

  int _contarFiltrosAtivos() {
    int total = 0;
    if (_categoriaSelecionada != 'Todas') total++;
    if (_mostrarApenasAlertas) total++;
    if (_dataCompraInicio != null || _dataCompraFim != null) total++;
    return total;
  }

  String _textoChipData() {
    if (_periodoCompraFiltro == '7dias') return 'Últimos 7 dias';
    if (_periodoCompraFiltro == '30dias') return 'Últimos 30 dias';
    if (_periodoCompraFiltro == 'esteMes') return 'Este mês';
    if (_dataCompraInicio != null && _dataCompraFim != null) {
      return '${DateFormat('dd/MM/yy').format(_dataCompraInicio!)} - ${DateFormat('dd/MM/yy').format(_dataCompraFim!)}';
    }
    if (_dataCompraInicio != null) {
      return 'A partir de ${DateFormat('dd/MM/yy').format(_dataCompraInicio!)}';
    }
    if (_dataCompraFim != null) {
      return 'Até ${DateFormat('dd/MM/yy').format(_dataCompraFim!)}';
    }
    return '';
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
      initialDate: _mesFiltro,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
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
      setState(() {
        _mesFiltro = DateTime(dataSelecionada.year, dataSelecionada.month, 1);
      });
    }
  }

  void _abrirModalFiltros(List<String> listaCategorias) {
    String tempCategoria = _categoriaSelecionada;
    bool tempApenasAlertas = _mostrarApenasAlertas;
    String tempPeriodo = _periodoCompraFiltro;
    DateTime? tempInicio = _dataCompraInicio;
    DateTime? tempFim = _dataCompraFim;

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
            void selecionarPeriodo(String periodo) {
              final agora = DateTime.now();
              final hoje = DateTime(agora.year, agora.month, agora.day);
              setModalState(() {
                tempPeriodo = periodo;
                if (periodo == 'Todos') {
                  tempInicio = null;
                  tempFim = null;
                } else if (periodo == '7dias') {
                  tempFim = hoje;
                  tempInicio = hoje.subtract(const Duration(days: 6));
                } else if (periodo == '30dias') {
                  tempFim = hoje;
                  tempInicio = hoje.subtract(const Duration(days: 29));
                } else if (periodo == 'esteMes') {
                  tempInicio = DateTime(agora.year, agora.month, 1);
                  tempFim = DateTime(agora.year, agora.month + 1, 0);
                }
              });
            }

            final opcoesPeriodo = [
              {'id': 'Todos', 'label': 'Todos'},
              {'id': '7dias', 'label': 'Últimos 7 dias'},
              {'id': '30dias', 'label': 'Últimos 30 dias'},
              {'id': 'esteMes', 'label': 'Este mês'},
            ];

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
                        Text(
                          'Filtrar Estoque',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _primaryColor),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.black54),
                          onPressed: () => Navigator.pop(modalContext),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // CATEGORIA
                    const Text('Categoria', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: listaCategorias.map((cat) {
                        final isSelected = tempCategoria == cat;
                        return ChoiceChip(
                          label: Text(
                            cat,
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
                    const SizedBox(height: 16),

                    // STATUS DO ESTOQUE (ALERTAS)
                    const Text('Status do Estoque', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(
                            'Todos os itens',
                            style: TextStyle(
                              color: !tempApenasAlertas ? Colors.white : Colors.black87,
                              fontWeight: !tempApenasAlertas ? FontWeight.bold : FontWeight.normal,
                              fontSize: 12,
                            ),
                          ),
                          selected: !tempApenasAlertas,
                          showCheckmark: false,
                          selectedColor: _primaryColor,
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(color: !tempApenasAlertas ? _primaryColor : _borderAccent),
                          ),
                          onSelected: (selected) {
                            if (selected) setModalState(() => tempApenasAlertas = false);
                          },
                        ),
                        ChoiceChip(
                          label: Text(
                            'Apenas em alerta',
                            style: TextStyle(
                              color: tempApenasAlertas ? Colors.white : Colors.red.shade800,
                              fontWeight: tempApenasAlertas ? FontWeight.bold : FontWeight.normal,
                              fontSize: 12,
                            ),
                          ),
                          selected: tempApenasAlertas,
                          showCheckmark: false,
                          selectedColor: Colors.red.shade700,
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(color: tempApenasAlertas ? Colors.red.shade700 : Colors.red.shade200),
                          ),
                          onSelected: (selected) {
                            if (selected) setModalState(() => tempApenasAlertas = true);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // DATA DA COMPRA
                    const Text('Data da Compra', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: opcoesPeriodo.map((op) {
                        final id = op['id']!;
                        final label = op['label']!;
                        final isSelected = tempPeriodo == id;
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
                            if (selected) selecionarPeriodo(id);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),

                    // INTERVALO PERSONALIZADO (DE / ATÉ)
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: tempInicio ?? DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2035),
                                builder: (context, child) {
                                  return Theme(
                                    data: Theme.of(context).copyWith(
                                      colorScheme: ColorScheme.light(primary: _primaryColor),
                                    ),
                                    child: child!,
                                  );
                                },
                              );
                              if (picked != null && ctx.mounted) {
                                setModalState(() {
                                  tempInicio = picked;
                                  if (tempFim != null && tempFim!.isBefore(picked)) {
                                    tempFim = picked;
                                  }
                                  tempPeriodo = 'personalizado';
                                });
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: tempInicio != null ? _primaryColor : _borderAccent),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      tempInicio != null
                                          ? 'De: ${DateFormat('dd/MM/yyyy').format(tempInicio!)}'
                                          : 'De: --/--/----',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: tempInicio != null ? Colors.black87 : Colors.grey.shade600,
                                        fontWeight: tempInicio != null ? FontWeight.w600 : FontWeight.normal,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Icon(Icons.calendar_today_outlined, size: 16, color: _primaryColor),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: tempFim ?? tempInicio ?? DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2035),
                                builder: (context, child) {
                                  return Theme(
                                    data: Theme.of(context).copyWith(
                                      colorScheme: ColorScheme.light(primary: _primaryColor),
                                    ),
                                    child: child!,
                                  );
                                },
                              );
                              if (picked != null && ctx.mounted) {
                                setModalState(() {
                                  tempFim = picked;
                                  if (tempInicio != null && tempInicio!.isAfter(picked)) {
                                    tempInicio = picked;
                                  }
                                  tempPeriodo = 'personalizado';
                                });
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: tempFim != null ? _primaryColor : _borderAccent),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      tempFim != null
                                          ? 'Até: ${DateFormat('dd/MM/yyyy').format(tempFim!)}'
                                          : 'Até: --/--/----',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: tempFim != null ? Colors.black87 : Colors.grey.shade600,
                                        fontWeight: tempFim != null ? FontWeight.w600 : FontWeight.normal,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Icon(Icons.calendar_today_outlined, size: 16, color: _primaryColor),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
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
                                tempCategoria = 'Todas';
                                tempApenasAlertas = false;
                                tempPeriodo = 'Todos';
                                tempInicio = null;
                                tempFim = null;
                              });
                              setState(() {
                                _categoriaSelecionada = 'Todas';
                                _mostrarApenasAlertas = false;
                                _periodoCompraFiltro = 'Todos';
                                _dataCompraInicio = null;
                                _dataCompraFim = null;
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
                                _categoriaSelecionada = tempCategoria;
                                _mostrarApenasAlertas = tempApenasAlertas;
                                _periodoCompraFiltro = tempPeriodo;
                                _dataCompraInicio = tempInicio;
                                _dataCompraFim = tempFim;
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

  void _abrirModalInsumo(BuildContext context, [Insumo? insumoExistente]) {
    final nomeController = TextEditingController(text: insumoExistente?.nome ?? '');
    final categoriaController = TextEditingController(text: insumoExistente?.categoria ?? 'Géis e Acrílicos');
    final quantidadeController = TextEditingController(text: insumoExistente?.quantidade.toString() ?? '1');

    bool semEstoqueMinimo = (insumoExistente?.estoqueMinimo ?? 1) < 0;
    final estoqueMinimoController = TextEditingController(text: semEstoqueMinimo ? '0' : (insumoExistente?.estoqueMinimo.toString() ?? '1'));
    final precoController = TextEditingController(text: insumoExistente?.precoPago.toStringAsFixed(2) ?? '0.00');
    DateTime dataCompra = insumoExistente?.dataCompra ?? DateTime.now();

    final List<String> categorias = ['Géis e Acrílicos', 'Preparadores', 'Esmaltes', 'Esmalte em Gel', 'Descartáveis', 'Ferramentas', 'Móveis e Aparelhos', 'Outros'];
    if (!categorias.contains(categoriaController.text) && categoriaController.text.isNotEmpty) categorias.add(categoriaController.text);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(insumoExistente == null ? 'Novo Insumo / Produto' : 'Editar Insumo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _primaryColor)),
                    const SizedBox(height: 16),
                    TextField(controller: nomeController, decoration: const InputDecoration(labelText: 'Nome do Produto', border: OutlineInputBorder()), textCapitalization: TextCapitalization.words),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: categoriaController.text,
                      decoration: const InputDecoration(labelText: 'Categoria', border: OutlineInputBorder()),
                      items: categorias.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                      onChanged: (v) { if (v != null) setModalState(() => categoriaController.text = v); },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: TextField(controller: quantidadeController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Qtd. Atual', border: OutlineInputBorder()))),
                        const SizedBox(width: 12),
                        Expanded(child: TextField(controller: estoqueMinimoController, keyboardType: TextInputType.number, enabled: !semEstoqueMinimo, decoration: InputDecoration(labelText: 'Qtd. Mínima', border: const OutlineInputBorder(), filled: semEstoqueMinimo, fillColor: Colors.grey.shade100))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      value: semEstoqueMinimo,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Não exige estoque mínimo', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      activeColor: _primaryColor,
                      controlAffinity: ListTileControlAffinity.leading,
                      onChanged: (val) { setModalState(() { semEstoqueMinimo = val ?? false; estoqueMinimoController.text = semEstoqueMinimo ? '0' : '1'; }); },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: TextField(controller: precoController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Preço Pago (R\$)', border: OutlineInputBorder()))),
                        const SizedBox(width: 12),
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: dataCompra,
                                firstDate: DateTime(2020),
                                lastDate: DateTime.now(),
                                builder: (context, child) { return Theme(data: Theme.of(context).copyWith(colorScheme: ColorScheme.light(primary: _primaryColor)), child: child!); }
                              );
                              if (picked != null) setModalState(() => dataCompra = picked);
                            },
                            child: InputDecorator(decoration: const InputDecoration(labelText: 'Data Compra', border: OutlineInputBorder()), child: Text(DateFormat('dd/MM/yyyy').format(dataCompra), style: const TextStyle(fontSize: 13)))
                          )
                        ),
                      ],
                    ),

                    // 📜 BLOCO VISUAL DO HISTÓRICO DE PREÇOS (Auditoria)
                    if (insumoExistente != null && insumoExistente.historicoPrecos.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.grey.shade200)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(children: [Icon(Icons.history, size: 16, color: Colors.grey), SizedBox(width: 6), Text('Histórico de Preços (Auditoria)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey))]),
                            const SizedBox(height: 8),
                            ...insumoExistente.historicoPrecos.map((h) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(h, style: TextStyle(fontSize: 11, color: h.startsWith('⬆️') ? Colors.red.shade800 : Colors.blue.shade800, fontWeight: FontWeight.w500)),
                            )),
                          ],
                        )
                      )
                    ],

                    const SizedBox(height: 20),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: _primaryColor),
                      icon: const Icon(Icons.check),
                      label: Text(insumoExistente == null ? 'Cadastrar Produto' : 'Salvar Alterações'),
                      onPressed: () {
                        if (nomeController.text.trim().isEmpty) return;

                        // 🧠 MATEMÁTICA DA INFLAÇÃO
                        final novoPreco = double.tryParse(precoController.text.replaceAll(',', '.')) ?? 0.0;
                        final precoAntigo = insumoExistente?.precoPago ?? novoPreco;

                        List<String> historicoAuditoria = List.from(insumoExistente?.historicoPrecos ?? []);
                        String? alertaInflacao;
                        Color corDoAlerta = Colors.green;

                        if (insumoExistente != null && novoPreco != precoAntigo) {
                          final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
                          final dataAtual = DateFormat('dd/MM/yyyy').format(DateTime.now());
                          final diferenca = novoPreco - precoAntigo;
                          final porcentagem = precoAntigo > 0 ? (diferenca / precoAntigo) * 100 : 0.0;

                          if (diferenca > 0) {
                            historicoAuditoria.insert(0, '⬆️ $dataAtual: Subiu de ${fmt.format(precoAntigo)} para ${fmt.format(novoPreco)} (+${porcentagem.toStringAsFixed(1)}%)');
                            alertaInflacao = '⚠️ INFLAÇÃO DETECTADA! Produto encareceu ${porcentagem.toStringAsFixed(1)}%.';
                            corDoAlerta = Colors.orange.shade900;
                          } else {
                            historicoAuditoria.insert(0, '⬇️ $dataAtual: Caiu de ${fmt.format(precoAntigo)} para ${fmt.format(novoPreco)} (${porcentagem.toStringAsFixed(1)}%)');
                            alertaInflacao = '📉 Produto mais barato! Sua margem de lucro vai aumentar.';
                            corDoAlerta = Colors.blue.shade700;
                          }
                        }

                        final novoInsumo = Insumo(
                          id: insumoExistente?.id ?? '',
                          nome: nomeController.text.trim(),
                          categoria: categoriaController.text,
                          quantidade: int.tryParse(quantidadeController.text) ?? 1,
                          estoqueMinimo: semEstoqueMinimo ? -1 : (int.tryParse(estoqueMinimoController.text) ?? 1),
                          precoPago: novoPreco,
                          dataCompra: dataCompra,
                          servicosVinculados: insumoExistente?.servicosVinculados ?? [],
                          ciclosDeUso: insumoExistente?.ciclosDeUso ?? [],
                          historicoPrecos: historicoAuditoria,
                        );

                        ref.read(estoqueControllerProvider.notifier).salvar(novoInsumo);
                        Navigator.pop(context);

                        if (alertaInflacao != null) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(alertaInflacao, style: const TextStyle(fontWeight: FontWeight.bold)),
                            backgroundColor: corDoAlerta,
                            duration: const Duration(seconds: 6),
                            behavior: SnackBarBehavior.floating,
                            margin: const EdgeInsets.all(16),
                          ));
                        }
                      },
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

  @override
  Widget build(BuildContext context) {
    final estoqueAsync = ref.watch(estoqueControllerProvider);
    final fmtMoeda = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    final fmtData = DateFormat('dd/MM/yyyy');

    final controleMes = Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: Icon(Icons.chevron_left, color: _primaryColor),
            onPressed: () {
              setState(() => _mesFiltro = DateTime(_mesFiltro.year, _mesFiltro.month - 1, 1));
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
                    DateFormat('MMMM yyyy', 'pt_BR').format(_mesFiltro).toUpperCase(),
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
              setState(() => _mesFiltro = DateTime(_mesFiltro.year, _mesFiltro.month + 1, 1));
            },
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAF9), // Fundo Geral Suave Sálvia
      appBar: AppBar(
        title: const Text('Estoque e Insumos', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: _lightAccent.withOpacity(0.5),
        actions: [
          IconButton(
            icon: Icon(Icons.add_circle, color: _primaryColor, size: 28),
            tooltip: 'Cadastrar Novo Insumo',
            onPressed: () => _abrirModalInsumo(context),
          )
        ],
      ),
      body: estoqueAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: _primaryColor)),
        error: (e, _) => Center(child: Text('Erro: $e')),
        data: (insumos) {
          final inicioMes = DateTime(_mesFiltro.year, _mesFiltro.month, 1);
          final fimMes = DateTime(_mesFiltro.year, _mesFiltro.month + 1, 0, 23, 59, 59);

          double gastoMes = 0;
          int itensEmAlerta = 0;
          final Set<String> categoriasSet = {};

          for (final i in insumos) {
            if (i.emAlerta && i.estoqueMinimo >= 0) itensEmAlerta++;
            if (i.categoria.isNotEmpty) categoriasSet.add(i.categoria);

            bool condicaoCat = _categoriaSelecionada == 'Todas' || i.categoria == _categoriaSelecionada;
            if (i.dataCompra.isAfter(inicioMes.subtract(const Duration(seconds: 1))) &&
                i.dataCompra.isBefore(fimMes.add(const Duration(seconds: 1))) && condicaoCat) {
              gastoMes += (i.precoPago * i.quantidade);
            }
          }

          final List<String> categoriasOrdenadas = categoriasSet.toList()..sort();
          final List<String> listaCategorias = ['Todas', ...categoriasOrdenadas];
          if (!listaCategorias.contains(_categoriaSelecionada)) _categoriaSelecionada = 'Todas';

          final insumosGeral = insumos.where((i) {
            final condicaoBusca = i.nome.toLowerCase().contains(_filtroBusca.toLowerCase()) || i.categoria.toLowerCase().contains(_filtroBusca.toLowerCase());
            final condicaoAlerta = _mostrarApenasAlertas ? (i.emAlerta && i.estoqueMinimo >= 0) : true;
            final condicaoCategoria = _categoriaSelecionada == 'Todas' || i.categoria == _categoriaSelecionada;

            bool condicaoData = true;
            if (_dataCompraInicio != null) {
              final inicioDia = DateTime(_dataCompraInicio!.year, _dataCompraInicio!.month, _dataCompraInicio!.day);
              if (i.dataCompra.isBefore(inicioDia)) condicaoData = false;
            }
            if (_dataCompraFim != null) {
              final fimDia = DateTime(_dataCompraFim!.year, _dataCompraFim!.month, _dataCompraFim!.day, 23, 59, 59, 999);
              if (i.dataCompra.isAfter(fimDia)) condicaoData = false;
            }

            return condicaoBusca && condicaoAlerta && condicaoCategoria && condicaoData;
          }).toList();

          return Column(
            children: [
              controleMes,
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    // Cartão de Compras
                    Expanded(
                      child: Card(
                        elevation: 0,
                        color: Colors.blueGrey.shade50,
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Compras no Mês', style: TextStyle(fontSize: 11, color: Colors.blueGrey.shade700, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text(fmtMoeda.format(gastoMes), style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.blueGrey.shade900))
                            ]
                          )
                        )
                      )
                    ),
                    const SizedBox(width: 8),
                    // Cartão de Alertas
                    Expanded(
                      child: Card(
                        elevation: _mostrarApenasAlertas ? 2 : 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: _mostrarApenasAlertas ? Colors.red.shade300 : Colors.transparent, width: _mostrarApenasAlertas ? 2 : 0)),
                        color: itensEmAlerta > 0 ? Colors.red.shade50 : _lightAccent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () { setState(() { _mostrarApenasAlertas = !_mostrarApenasAlertas; }); },
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Alertas', style: TextStyle(fontSize: 11, color: itensEmAlerta > 0 ? Colors.red.shade900 : _primaryColor, fontWeight: FontWeight.bold)),
                                    if (_mostrarApenasAlertas) Icon(Icons.filter_alt, size: 14, color: Colors.red.shade900)
                                  ]
                                ),
                                const SizedBox(height: 4),
                                Text('$itensEmAlerta produtos', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: itensEmAlerta > 0 ? Colors.red.shade900 : _primaryColor))
                              ]
                            )
                          )
                        )
                      )
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _buildAbaLista(insumosGeral, listaCategorias, fmtData),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAbaLista(List<Insumo> insumosFiltrados, List<String> listaCategorias, DateFormat fmtData) {
    final filtrosAtivos = _contarFiltrosAtivos();

    return Column(
      children: [
        // 🔍 BUSCA + BOTÃO DE FILTROS COMPACTO
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _filtroBusca = v),
                  decoration: InputDecoration(
                    hintText: 'Buscar insumo por nome...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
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
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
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
                  onPressed: () => _abrirModalFiltros(listaCategorias),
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

        // 🏷️ CHIPS ATIVOS SOB DEMANDA
        if (filtrosAtivos > 0)
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                if (_categoriaSelecionada != 'Todas')
                  _buildChipFiltroAtivo(_categoriaSelecionada, () {
                    setState(() => _categoriaSelecionada = 'Todas');
                  }),
                if (_mostrarApenasAlertas)
                  _buildChipFiltroAtivo('Apenas alertas', () {
                    setState(() => _mostrarApenasAlertas = false);
                  }),
                if (_dataCompraInicio != null || _dataCompraFim != null)
                  _buildChipFiltroAtivo(_textoChipData(), () {
                    setState(() {
                      _periodoCompraFiltro = 'Todos';
                      _dataCompraInicio = null;
                      _dataCompraFim = null;
                    });
                  }),
              ],
            ),
          ),

        const SizedBox(height: 8),

        Expanded(
          child: insumosFiltrados.isEmpty
            ? const Center(child: Text('Nenhum insumo encontrado para este filtro.', style: TextStyle(color: Colors.grey)))
            : ListView.builder(
            padding: const EdgeInsets.only(left: 16, right: 16, bottom: 80),
            itemCount: insumosFiltrados.length,
            itemBuilder: (context, index) {
              final item = insumosFiltrados[index];
              final isAlerta = item.emAlerta && item.estoqueMinimo >= 0;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: _borderAccent)),
                child: ListTile(
                  leading: CircleAvatar(backgroundColor: isAlerta ? Colors.red.shade100 : _lightAccent, child: Icon(isAlerta ? Icons.warning_amber : Icons.inventory_2, color: isAlerta ? Colors.red.shade800 : _primaryColor, size: 20)),
                  title: Text(item.nome, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${item.categoria} • Armário: ${item.quantidade} un', style: TextStyle(color: isAlerta ? Colors.red.shade700 : Colors.grey)),
                      Text('Compra: ${fmtData.format(item.dataCompra)}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(onTap: () => _abrirModalInsumo(context, item), child: const Icon(Icons.edit_outlined, size: 20, color: Colors.grey)),
                      const SizedBox(width: 12),
                      InkWell(
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Excluir Produto?'),
                              content: Text('Tem certeza que deseja excluir "${item.nome}" do estoque?\nEsta ação não poderá ser desfeita.'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Cancelar'),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    ref.read(estoqueControllerProvider.notifier).deletar(item.id);
                                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Produto excluído com sucesso!'), backgroundColor: Colors.red));
                                  },
                                  child: const Text('Sim, Excluir'),
                                ),
                              ],
                            ),
                          );
                        },
                        child: Icon(Icons.delete_outline, size: 20, color: Colors.red.shade300)
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
