import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/nova_colors.dart';
import '../../../core/theme/nova_shape.dart';
import '../../../core/theme/nova_spacing.dart';
import '../../../core/theme/nova_typography.dart';
import '../../../core/widgets/nova_icon_button.dart';
import '../../../data/export/csv_export.dart';
import '../../../data/export/local_export.dart';
import '../../../data/models/conversation_turn.dart';
import '../../../data/repository/nova_repository_scope.dart';

/// Chat-style conversation history shared by phone and desktop. It has no
/// navigation destination: it opens from the «Audio en directo» card. Search
/// and CSV export operate only on turns already delivered by `/sync`.
class ConversationHistorySheet extends StatefulWidget {
  const ConversationHistorySheet({this.exporter, super.key});

  /// Injectable in tests; production uses the application documents directory.
  final NovaLocalFileExporter? exporter;

  @override
  State<ConversationHistorySheet> createState() =>
      _ConversationHistorySheetState();
}

class _ConversationHistorySheetState extends State<ConversationHistorySheet> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<NovaTurn> _filtered(List<NovaTurn> turns) {
    final needle = _query.trim().toLowerCase();
    if (needle.isEmpty) return turns;
    return turns
        .where(
          (NovaTurn turn) =>
              turn.userText.toLowerCase().contains(needle) ||
              turn.responseText.toLowerCase().contains(needle),
        )
        .toList();
  }

  Future<void> _export(List<NovaTurn> turns) async {
    if (turns.isEmpty) return;
    final exporter = widget.exporter ?? const NovaPathProviderExporter();
    final csv = NovaCsvExport.turns(turns);
    final path = await exporter.writeText('nova_historial.csv', csv);
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        key: const Key('history-export-notice'),
        content: Text('CSV exportado: $path'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = NovaRepositoryScope.of(context);
    final synced = repository.turns.take(200).toList();
    final turns = _filtered(synced);

    return SizedBox(
      key: const Key('conversation-history-sheet'),
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: NovaColors.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: const Border(
                top: BorderSide(color: NovaColors.border, width: 1),
              ),
            ),
            child: SafeArea(
              top: false,
              bottom: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(top: 12),
                    decoration: BoxDecoration(
                      color: NovaColors.border,
                      borderRadius: NovaShape.pill,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      NovaSpacing.margin,
                      NovaSpacing.md,
                      NovaSpacing.md,
                      NovaSpacing.sm,
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Historial de conversación',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: NovaTypography.headlineMedium,
                          ),
                        ),
                        const SizedBox(width: NovaSpacing.xs),
                        Flexible(
                          child: FittedBox(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: NovaColors.mist,
                                borderRadius: NovaShape.pill,
                              ),
                              child: Text(
                                '${turns.length} interacciones',
                                style: NovaTypography.caption.copyWith(
                                  color: NovaColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        NovaIconButton(
                          icon: Icons.close,
                          label: 'Cerrar historial de conversación',
                          onPressed: () => Navigator.of(context).pop(),
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: NovaSpacing.margin,
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            key: const Key('history-search'),
                            controller: _search,
                            onChanged: (String value) =>
                                setState(() => _query = value),
                            decoration: InputDecoration(
                              hintText: 'Buscar en preguntas y respuestas',
                              prefixIcon: const Icon(Icons.search),
                              filled: true,
                              fillColor: NovaColors.mist,
                              border: OutlineInputBorder(
                                borderRadius: NovaShape.control,
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: NovaSpacing.xs),
                        IconButton(
                          key: const Key('history-export-csv'),
                          icon: const Icon(Icons.file_download),
                          tooltip: 'Exportar historial (CSV)',
                          color: NovaColors.primary,
                          onPressed: turns.isEmpty
                              ? null
                              : () => unawaited(_export(turns)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: NovaSpacing.sm),
                  Expanded(
                    child: synced.isEmpty
                        ? const _EmptyState()
                        : turns.isEmpty
                            ? const _NoResults()
                            : ListView.separated(
                                key: const Key('conversation-history-list'),
                                padding: const EdgeInsets.fromLTRB(
                                  NovaSpacing.margin,
                                  NovaSpacing.xs,
                                  NovaSpacing.margin,
                                  NovaSpacing.md,
                                ),
                                itemCount: turns.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: NovaSpacing.md),
                                itemBuilder: (BuildContext context, int index) =>
                                    _TurnBubble(turn: turns[index]),
                              ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(NovaSpacing.xl),
        child: Column(
          key: const Key('conversation-history-empty'),
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.chat_bubble_outline,
              size: 44,
              color: NovaColors.primary,
            ),
            const SizedBox(height: NovaSpacing.md),
            Text(
              'Aún no hay conversaciones',
              textAlign: TextAlign.center,
              style: NovaTypography.titleMedium,
            ),
            const SizedBox(height: NovaSpacing.xs),
            Text(
              'Cuando hables con Nova, tus preguntas y respuestas aparecerán aquí.',
              textAlign: TextAlign.center,
              style: NovaTypography.bodyMedium.copyWith(
                color: NovaColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults();

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('history-search-empty'),
      child: Text(
        'Sin resultados para esta búsqueda',
        style: NovaTypography.bodyMedium.copyWith(color: NovaColors.muted),
      ),
    );
  }
}

class _TurnBubble extends StatelessWidget {
  const _TurnBubble({required this.turn});

  final NovaTurn turn;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: Key('conversation-turn-${turn.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            Flexible(
              child: _Bubble(
                text: turn.userText,
                fromUser: true,
                bubbleKey: Key('conversation-user-${turn.id}'),
              ),
            ),
          ],
        ),
        const SizedBox(height: NovaSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: <Widget>[
            Flexible(
              child: _Bubble(
                text: turn.responseText,
                fromUser: false,
                bubbleKey: Key('conversation-assistant-${turn.id}'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.text,
    required this.fromUser,
    required this.bubbleKey,
  });

  final String text;
  final bool fromUser;
  final Key bubbleKey;

  @override
  Widget build(BuildContext context) {
    final background = fromUser ? NovaColors.primary : NovaColors.mist;
    final foreground = fromUser ? Colors.white : NovaColors.ink;
    return Container(
      key: bubbleKey,
      padding: const EdgeInsets.symmetric(
        horizontal: NovaSpacing.md,
        vertical: NovaSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: fromUser
            ? const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
                bottomLeft: Radius.circular(16),
              )
            : const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
                bottomRight: Radius.circular(16),
              ),
      ),
      child: Text(
        text,
        style: NovaTypography.bodyMedium.copyWith(color: foreground),
      ),
    );
  }
}
