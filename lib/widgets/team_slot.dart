import 'package:flutter/material.dart';
import '../models/pokemon.dart';
import 'type_badge.dart';
import 'offline_image.dart';

class TeamSlot extends StatelessWidget {
  final int index;
  final Pokemon? pokemon;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  const TeamSlot({
    super.key,
    required this.index,
    this.pokemon,
    required this.onTap,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      layoutBuilder: (Widget? currentChild, List<Widget> previousChildren) {
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            ...previousChildren,
            if (currentChild != null) currentChild,
          ],
        );
      },
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1.0).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
            ),
            child: child,
          ),
        );
      },
      child: pokemon == null
          ? _buildEmptySlot(context, key: const ValueKey('empty'))
          : _buildFilledSlot(context, key: ValueKey(pokemon!.id)),
    );
  }

  Widget _buildEmptySlot(BuildContext context, {Key? key}) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.grey[700]!.withValues(alpha: 0.5),
            width: 2,
            strokeAlign: BorderSide.strokeAlignInside,
          ),
          color: const Color(0xFF1A1A2E),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.grey[800]!.withValues(alpha: 0.5),
              ),
              child: Icon(
                Icons.add_rounded,
                color: Colors.grey[500],
                size: 28,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Slot ${index + 1}',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilledSlot(BuildContext context, {Key? key}) {
    final mon = pokemon!;
    final typeColor = TypeColors.getColor(mon.primaryType);

    return GestureDetector(
      key: key,
      onTap: onTap,
      onDoubleTap: onRemove,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF1E1E2E),
              Color.lerp(const Color(0xFF1E1E2E), typeColor, 0.25)!,
            ],
          ),
          border: Border.all(
            color: typeColor.withValues(alpha: 0.3),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: typeColor.withValues(alpha: 0.15),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Background pokeball
            Positioned(
              right: -10,
              bottom: -10,
              child: Icon(
                Icons.catching_pokemon,
                size: 70,
                color: Colors.white.withValues(alpha: 0.04),
              ),
            ),

            // Content
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Pokemon image
                  Expanded(
                    child: OfflineImage(
                      pokemonId: mon.id,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 6),
                  // Name
                  Text(
                    mon.displayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  // Types
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 4,
                    runSpacing: 4,
                    children: mon.types
                        .map((t) => TypeBadge(type: t))
                        .toList(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
