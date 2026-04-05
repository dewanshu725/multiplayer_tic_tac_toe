import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tictactoe_client/providers/match_provider.dart';
import 'package:tictactoe_client/services/match_service.dart';
import 'package:tictactoe_client/widgets/responsive_layout.dart';

class PrivateMatchScreen extends ConsumerStatefulWidget {
  const PrivateMatchScreen({super.key});

  @override
  ConsumerState<PrivateMatchScreen> createState() => _PrivateMatchScreenState();
}

class _PrivateMatchScreenState extends ConsumerState<PrivateMatchScreen> {
  final _joinController = TextEditingController();
  String? _createdMatchId;
  bool _isCreating = false;
  bool _isJoining = false;
  String? _error;

  @override
  void dispose() {
    _joinController.dispose();
    super.dispose();
  }

  Future<void> _createMatch() async {
    setState(() {
      _isCreating = true;
      _error = null;
    });

    try {
      final matchId = await MatchService.instance.createPrivateMatch();

      // Join the match we just created
      await ref.read(matchProvider.notifier).joinMatch(matchId);

      setState(() {
        _createdMatchId = matchId;
        _isCreating = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isCreating = false;
      });
    }
  }

  Future<void> _joinMatch() async {
    final matchId = _joinController.text.trim();
    if (matchId.isEmpty) return;

    setState(() {
      _isJoining = true;
      _error = null;
    });

    try {
      // Validate match exists and is joinable before attempting to join
      final validationError = await MatchService.instance.validateMatch(matchId);
      if (validationError != null) {
        setState(() {
          _error = validationError;
          _isJoining = false;
        });
        return;
      }

      await ref.read(matchProvider.notifier).joinMatch(matchId);
      if (mounted) context.go('/game');
    } catch (e) {
      setState(() {
        _error = 'Failed to join match: $e';
        _isJoining = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // If we created a match and the game starts, navigate to game screen
    ref.listen(matchProvider, (prev, next) {
      if (_createdMatchId != null &&
          next.players.length >= 2 &&
          next.phase.name == 'playing') {
        context.go('/game');
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Play with Friend')),
      body: ResponsiveLayout(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_createdMatchId != null) ...[
                _WaitingView(
                  matchId: _createdMatchId!,
                  onCancel: () {
                    ref.read(matchProvider.notifier).leaveMatch();
                    setState(() => _createdMatchId = null);
                  },
                ),
              ] else ...[
                // Create section
                Text(
                  'Create a game',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Create a room and share the code with your friend',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white38,
                      ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _isCreating ? null : _createMatch,
                  icon: _isCreating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add),
                  label: const Text('Create Room'),
                ),

                const SizedBox(height: 40),
                const Divider(color: Colors.white12),
                const SizedBox(height: 40),

                // Join section
                Text(
                  'Join a game',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Enter the match code from your friend',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white38,
                      ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _joinController,
                  decoration: const InputDecoration(
                    hintText: 'Match ID',
                    prefixIcon: Icon(Icons.vpn_key),
                  ),
                  onSubmitted: (_) => _joinMatch(),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _isJoining ? null : _joinMatch,
                  icon: _isJoining
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.login),
                  label: const Text('Join Room'),
                ),
              ],

              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(
                  _error!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WaitingView extends StatelessWidget {
  final String matchId;
  final VoidCallback onCancel;

  const _WaitingView({required this.matchId, required this.onCancel});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 24),
        Text(
          'Waiting for friend to join...',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.white,
              ),
        ),
        const SizedBox(height: 24),
        Text(
          'Share this code:',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.white54,
              ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: SelectableText(
            matchId,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white,
                  fontFamily: 'monospace',
                  fontSize: 13,
                ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 16),
        TextButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: matchId));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Match ID copied!'),
                duration: Duration(seconds: 2),
              ),
            );
          },
          icon: const Icon(Icons.copy, size: 18),
          label: const Text('Copy Code'),
        ),
        const SizedBox(height: 24),
        OutlinedButton(
          onPressed: onCancel,
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white54,
            side: const BorderSide(color: Colors.white24),
          ),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
